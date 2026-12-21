class Admin::PagesController < Admin::ResourceController
  before_action :initialize_meta_rows_and_buttons, :only => [:new, :edit, :create, :update]
  before_action :count_deleted_pages, :only => [:destroy]
  
  class PreviewStop < ActiveRecord::Rollback
    def message
      'Changes not saved!'
    end
  end

  responses do |r|
    r.plural.js do
      if params[:page_id].present?
        @level = params[:level].to_i
        @template_name = 'index'
        self.models = Page.find(params[:page_id]).listed_children.to_a
        response.headers['Content-Type'] = 'text/html;charset=utf-8'
        render :action => 'children', :layout => false
      else
        head :bad_request
      end
    end
  end

  def index
    @homepage = Page.find_by_parent_id(nil)
    response_for :plural
  end

  def new
    @page = self.model = model_class.new_with_defaults
    assign_page_attributes
    response_for :new
  end
  
  def preview
    render_preview
  rescue PreviewStop => exception
    render :text => exception.message unless @performed_render
  end

  # Lists the pages a page could be moved under (#471), the non-drag way to
  # move it to another parent. The form sends to position.
  def move
    @page = Page.find(params[:id])
    return redirect_to(admin_pages_path) if @page.parent_id.nil?
    @parents = move_choices(Page.find_by(parent_id: nil), @page)
  end

  # Moves a page (#471). position is first, last, up or down, or before or
  # after names a sibling's id; parent_id moves it to another parent, last
  # there, or before or after one of its children. Placing a page among
  # siblings needs the tree listed by position, since the order can't be
  # seen otherwise; moving to another parent doesn't.
  def position
    status, error, page, parent = Page.transaction do
      # Lock the tree before validating ancestry so simultaneous moves
      # cannot place two pages under each other.
      Page.lock.find_by(parent_id: nil)
      reposition_page
    end

    return respond_to_position(status, error: error) if error

    clear_model_cache
    if parent
      expand_rows(parent)
      respond_to_position(status, notice: t("text.pages.moved", title: page.title, url: page.url))
    else
      respond_to_position(status)
    end
  end

  private
    def reposition_page
      page = Page.find(params[:id])
      parent = params[:parent_id].present? ? Page.find_by(id: params[:parent_id]) : page.parent
      error = move_error(page, parent)
      target = new_position(page, parent) unless error
      if error || target.nil?
        return [:unprocessable_entity, error || t("text.pages.reorder_failed")]
      end

      if parent.id == page.parent_id
        page.update!(position: target) unless target == :unchanged
        [:no_content]
      else
        page.parent = parent
        page.position = target unless target == :unchanged
        page.save!
        [:ok, nil, page, parent]
      end
    end

    def respond_to_position(status, error: nil, notice: nil)
      flash[:notice] = notice if notice
      if request.xhr?
        return render(plain: error, status: status) if error
        notice ? render(plain: notice, status: status) : head(status)
      else
        flash[:error] = error if error
        redirect_to admin_pages_path, status: :see_other
      end
    end

    # Why the page can't go under parent, or nil if it can.
    def move_error(page, parent)
      return t("text.pages.reorder_failed") if parent.nil? || page.parent_id.nil?
      return if parent.id == page.parent_id
      if parent == page || parent.ancestors.include?(page)
        t("text.pages.move_into_itself")
      elsif !child_allowed?(parent, page)
        t("text.pages.move_not_allowed", parent: parent.title)
      elsif parent.children.where(slug: page.slug).where.not(id: page.id).exists?
        t("text.pages.move_slug_taken", slug: page.slug, parent: parent.title)
      end
    end

    # Page types can limit what goes below them, as the Add Child menu does.
    def child_allowed?(parent, page)
      allowed = parent.allowed_children_cache.to_s.split(",")
      allowed.empty? || allowed.include?(page.class_name.presence || "Page")
    end

    # The position to give the page under parent, :unchanged to leave it
    # (last under a new parent, or in its place in the order), or nil if the
    # request can't be carried out.
    def new_position(page, parent)
      moving = parent.id != page.parent_id
      siblings = Page.where(parent_id: parent.id).where.not(id: page.id)
      placing = params[:before].present? || params[:after].present? || params[:position].present?
      return(moving || params[:parent_id].present? ? :unchanged : nil) unless placing
      return if Page.child_order != "position"
      if (id = params[:before].presence || params[:after].presence)
        sibling = siblings.find_by(id: id) or return
        return params[:before].present? ? { before: sibling } : { after: sibling }
      end
      case params[:position]
      when "first", "last" then params[:position].to_sym
      when "up"
        return if moving
        previous = siblings.where(position: ...page.position).order(:position).last
        previous ? { before: previous } : :unchanged
      when "down"
        return if moving
        following = siblings.where(position: (page.position + 1)..).order(:position).first
        following ? { after: following } : :unchanged
      end
    end

    # The pages a page can go under, in tree order with their depth: all but
    # the page itself and the pages below it.
    def move_choices(root, page, depth = 0, list = [])
      return list if root.nil? || root == page
      list << [root, depth]
      root.children.each { |child| move_choices(child, page, depth + 1, list) }
      list
    end

    # Opens the new parent and the pages above it in the tree, so the moved
    # page shows where it went. The tree controller keeps the same cookie.
    def expand_rows(parent)
      rows = cookies[:expanded_rows].to_s.split(",").filter_map { |id| Integer(id, exception: false) }
      rows |= [parent, *parent.ancestors].map(&:id)
      cookies[:expanded_rows] = { value: rows.join(","), path: admin_pages_path.delete_suffix("/pages"), same_site: :lax }
    end

    def assign_page_attributes
      if params[:page_id].blank?
        self.model.slug = '/'
      end
      self.model.parent_id = params[:page_id]
    end

    def model_class
      if Page.descendants.any? { |d| d.to_s == params[:page_class] }
        params[:page_class].constantize
      elsif params[:page_id]
        Page.find(params[:page_id]).children
      else
        Page
      end
    end
      
    def render_preview
      Page.transaction do
        page_class = Page.descendants.include?(model_class) ? model_class : Page
        if request.referer =~ %r{/admin/pages/(\d+)/edit}
          page = Page.find($1).becomes(page_class)
          page.assign_attributes(params[:page].permit!)
          page.published_at ||= Time.now
        else
          page = page_class.new(params[:page].permit!)
          page.published_at = page.updated_at = page.created_at = Time.now
          page.parent = Page.find($1) if request.referer =~ %r{/admin/pages/(\d+)/children/new}
        end
        page.pagination_parameters = pagination_parameters
        process_with_exception(page)
      end
    end
    
    def process_with_exception(page)
      page.process(request, response)
      @performed_render = true
      raise PreviewStop
    end

    def count_deleted_pages
      @count = model.children.count + 1
    end

    def initialize_meta_rows_and_buttons
      @buttons_partials ||= []
      @meta ||= []
      @meta << {:field => "slug", :type => "text_field", :args => [{:class => 'textbox', :maxlength => 100}]}
      @meta << {:field => "breadcrumb", :type => "text_field", :args => [{:class => 'textbox', :maxlength => 160}]}
    end
end
