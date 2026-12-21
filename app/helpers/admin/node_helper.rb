module Admin::NodeHelper

  def render_node(page, locals = {})
    @current_node = page
    page.extend MenuRenderer
    page.view = self
    if page.additional_menu_features?
      page.extend(*page.menu_renderer_modules)
    end
    locals.reverse_merge!(:level => 0, :simple => false).merge!(:page => page)
    render :partial => 'admin/pages/node', :locals =>  locals
  end

  def homepage
    @homepage ||= Page.find_by_parent_id(nil)
  end

  def show_all?
    controller.action_name == 'remove'
  end

  def expanded_rows
    unless @expanded_rows
      @expanded_rows = case
      when rows = cookies[:expanded_rows]
        rows.split(',').map { |x| Integer(x) rescue nil }.compact
      else
        []
      end

      if homepage and !@expanded_rows.include?(homepage.id)
        @expanded_rows << homepage.id
      end
    end
    @expanded_rows
  end

  def expanded
    show_all? || expanded_rows.include?(@current_node.id)
  end

  def padding_left(level)
    (level * 23) + 9
  end

  def children_class
    unless @current_node.children.empty?
      if expanded
        " children_visible"
      else
        " children_hidden"
      end
    else
      " no_children"
    end
  end

  # Whether a row can be moved to another parent (#471): not the homepage,
  # and not in the remove page's simple tree.
  def movable?(level, simple)
    !simple && level > 0
  end

  # Whether a row can also be placed among its siblings: only while children
  # are listed by position.
  def reorderable?(level, simple)
    return false unless movable?(level, simple)
    @position_order = (Page.admin_child_order == "position") if @position_order.nil?
    @position_order
  end

  # The link to the page for moving a page to another parent, which works
  # without dragging.
  def move_link(page)
    link_to t("move"), move_admin_page_path(page), class: "action move_to",
            "aria-label": "#{t("move")}: #{page.title}"
  end

  # Move Up and Move Down buttons, which work without JavaScript; the
  # reorder controller sends them in the background. first and last
  # disable the buttons that would do nothing; nil leaves both enabled.
  def move_buttons(page, first:, last:)
    [["up", first, "move_up", "&#8593;"], ["down", last, "move_down", "&#8595;"]].map do |direction, disabled, label, arrow|
      button_to(arrow.html_safe, position_admin_page_path(page), method: :patch,
                params: { position: direction }, disabled: disabled == true,
                class: "move", form_class: "move_#{direction}",
                title: t(label), "aria-label": "#{t(label)}: #{page.title}",
                form: { "data-reorder-direction": direction })
    end.join.html_safe
  end

  def virtual_class
    @current_node.virtual? ? " virtual": ""
  end

  def expander(level)
    unless @current_node.children.empty? or level == 0
      image((expanded ? "collapse" : "expand"),
            :class => "expander", :alt => 'toggle children',
            :title => '', :role => "button", :tabindex => 0,
            :"aria-expanded" => expanded.to_s)
    else
      "".html_safe
    end
  end

  def icon
    icon_name = @current_node.virtual? ? 'virtual_page' : 'page'
    image(icon_name, :class => "icon", :alt => '', :title => '')
  end

  def node_title
    %{<span class="title">#{ h(@current_node.title) }</span>}.html_safe
  end

  def page_type
    display_name = @current_node.class.display_name
    if display_name == 'Page'
      ""
    else
      %{<span class="info">(#{ h(display_name) })</span>}.html_safe
    end
  end

  def spinner
    image('spinner.gif',
            :class => 'busy', :id => "busy_#{@current_node.id}",
            :alt => "",  :title => "",
            :style => 'display: none;')
  end
end
