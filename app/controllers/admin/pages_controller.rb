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

  # Moves a page among its siblings (#471): position is first, last, up or
  # down, or before or after names a sibling's id. Only while the tree is
  # listed by position, since the order can't be seen otherwise. Moving to
  # another parent isn't done here.
  def position
    page = Page.find(params[:id])
    target = new_position(page)
    if target.nil?
      return respond_to_position(:unprocessable_entity, t("text.pages.reorder_failed"))
    end
    page.update!(position: target) unless target == :unchanged
    clear_model_cache
    respond_to_position(:no_content)
  end

  private
    def respond_to_position(status, error = nil)
      if request.xhr?
        error ? render(plain: error, status: status) : head(status)
      else
        flash[:error] = error if error
        redirect_to admin_pages_path, status: :see_other
      end
    end

    # The position to give the page, :unchanged if it's already there, or
    # nil if the request can't be carried out.
    def new_position(page)
      return if page.parent_id.nil? || Page.child_order != "position"
      siblings = Page.where(parent_id: page.parent_id).where.not(id: page.id)
      if (id = params[:before].presence || params[:after].presence)
        sibling = siblings.find_by(id: id) or return
        return params[:before].present? ? { before: sibling } : { after: sibling }
      end
      case params[:position]
      when "first", "last" then params[:position].to_sym
      when "up"
        previous = siblings.where(position: ...page.position).order(:position).last
        previous ? { before: previous } : :unchanged
      when "down"
        following = siblings.where(position: (page.position + 1)..).order(:position).first
        following ? { after: following } : :unchanged
      end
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
