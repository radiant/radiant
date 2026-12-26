module StandardTags

  include Radiant::Taggable
  include LocalTime

  require "will_paginate/view_helpers"
  include WillPaginate::ViewHelpers

  class TagError < StandardError; end
  class RequiredAttributeError < StandardError; end

  desc %{
    Makes the page tags inside it refer to the page being shown.

    Tags such as @<r:title />@ and @<r:link />@ refer to the *current page*. That
    starts as the page being shown, but inside tags such as @<r:children:each>@,
    @<r:parent>@ and @<r:find>@ it is the page they found. Use this tag inside one
    of them to get back to the page being shown.

    *Usage:*

    <pre><code><r:children:each>
      <r:title /> is a child of <r:page><r:title /></r:page>
    </r:children:each></code></pre>
  }
  tag 'page' do |tag|
    tag.locals.page = tag.globals.page
    tag.expand
  end

  {
    :breadcrumb => "Renders the breadcrumb of the current page: the short title @<r:breadcrumbs />@ uses for it.",
    :slug => "Renders the slug of the current page: its own part of the path, such as @article@ in @/news/article/@.",
    :title => "Renders the title of the current page."
  }.each do |method, description|
    desc %{
      #{description}

      *Usage:*

      <pre><code><r:#{method} /></code></pre>
    }
    tag method.to_s do |tag|
      tag.locals.page.send(method)
    end
  end

  desc %{
    Renders the path of the current page: its address without the site's name,
    such as @/news/article/@. The tag's old name, @<r:url />@, still works but is
    deprecated.

    *Usage:*

    <pre><code><a href="<r:path />">Read more</a></code></pre>
  }
  tag 'path' do |tag|
    relative_url_for(tag.locals.page.path, tag.globals.page.request)
  end
  deprecated_tag 'url', :substitute => 'path', :deadline => '1.2'

  desc %{
    Gives access to a page's children: the pages directly below it. It renders
    nothing itself; use it around the tags below, or join their names to it, as
    in @<r:children:each>@.

    *Usage:*

    <pre><code><r:children>
      <r:count /> pages: <r:each><r:link /> </r:each>
    </r:children></code></pre>
  }
  tag 'children' do |tag|
    tag.locals.children = tag.locals.page.children
    tag.expand
  end

  desc %{
    Renders the number of children. Only published pages are counted, unless
    @status@ is given, which works as on @<r:children:each>@.

    *Usage:*

    <pre><code><r:children:count [status="draft|reviewed|scheduled|published|hidden|all"] /></code></pre>
  }
  tag 'children:count' do |tag|
    options = children_find_options(tag)
    apply_find_options(tag.locals.children, options).count
  end

  desc %{
    Renders its contents for the first child. Inside this tag all page attribute
    tags refer to that child. Takes the same @by@, @order@ and @status@ attributes
    as @<r:children:each>@. Renders nothing if there are no children.

    *Usage:*

    <pre><code><r:children:first>...</r:children:first></code></pre>
  }
  tag 'children:first' do |tag|
    options = children_find_options(tag)
    children = apply_find_options(tag.locals.children, options)
    if first = children.first
      tag.locals.page = first
      tag.expand
    end
  end

  desc %{
    Renders its contents for the last child. Inside this tag all page attribute
    tags refer to that child. Takes the same @by@, @order@ and @status@ attributes
    as @<r:children:each>@. Renders nothing if there are no children.

    *Usage:*

    <pre><code><r:children:last>...</r:children:last></code></pre>
  }
  tag 'children:last' do |tag|
    options = children_find_options(tag)
    children = apply_find_options(tag.locals.children, options)
    if last = children.last
      tag.locals.page = last
      tag.expand
    end
  end

  desc %{
    Cycles through each of the children. Inside this tag all page attribute tags
    are mapped to the current child page.

    Without @by@, children are listed in the order set by the
    @defaults.page.child_order@ setting. New sites start with manual @position@.
    Sites without a stored setting use @published_at@. @order="desc"@ reverses the
    order.

    Only published pages are listed, unless @status@ is given. On the development
    site (see @<r:if_dev>@) pages of every status are listed. Virtual pages, such as
    a File Not Found page, are never listed.

    Use @limit@ to list only so many children, and @offset@ to skip that many first.

    Supply @paginated="true"@ to list the children a page at a time, with links to
    the other pages below them. @per_page@ sets how many are on each page; without
    it, the @pagination.per_page@ setting is used, or 20. The links can be changed
    with @previous_label@, @next_label@, @class@, @separator@, @inner_window@,
    @outer_window@ and @container@. @limit@ and @offset@ are ignored.

    *Usage:*

    <pre><code><r:children:each [offset="number"] [limit="number"]
     [by="position|published_at|updated_at|created_at|slug|title|breadcrumb"]
     [order="asc|desc"]
     [status="draft|reviewed|scheduled|published|hidden|all"]
     [paginated="true"]
     [per_page="number"]
     >
     ...
    </r:children:each>
    </code></pre>
  }
  tag 'children:each' do |tag|
    render_children_with_pagination(tag)
  end

  desc %{
    Renders the links between the pages of a paginated list. It is not usually
    called directly. Supply @paginated="true"@ when you display a list and it will
    automatically display only the current page of results, with these links at the
    bottom.

    * @previous_label@ and @next_label@ change the words of the first and last links
    * @class@ changes the class of the element around the links
    * @container="false"@ leaves that element out
    * @separator@ goes between the links
    * @inner_window@ is how many page numbers to show each side of the current one
    * @outer_window@ is how many to show at each end

    *Usage:*

    <pre><code><r:children:each paginated="true" per_page="50" container="false" previous_label="foo" next_label="bar">
      <r:link />
    </r:children:each>
    </code></pre>
  }
  tag 'pagination' do |tag|
    if tag.locals.paginated_list
      will_paginate(tag.locals.paginated_list, will_paginate_options(tag))
    end
  end

  desc %{
    Sets the page context to the current page's next sibling, in the same order
    as @<r:children:each>@: the @defaults.page.child_order@ setting unless @by@
    is given. Renders nothing if there is no next sibling. Like
    @<r:children:each>@, it skips virtual pages and, on the live site, pages
    that are not published; @status@ works as it does there.

    *Usage:*

    <pre><code><r:next [by="position|published_at|title|..."] [status="..."]><r:link /></r:next></code></pre>
  }
  tag 'next' do |tag|
    if sibling = find_sibling(tag, :next)
      tag.locals.page = sibling
      tag.expand
    end
  end

  desc %{
    Sets the page context to the current page's previous sibling, in the same
    order as @<r:children:each>@. Takes the same attributes as @<r:next>@.

    *Usage:*

    <pre><code><r:previous [by="position|published_at|title|..."] [status="..."]><r:link /></r:previous></code></pre>
  }
  tag 'previous' do |tag|
    if sibling = find_sibling(tag, :previous)
      tag.locals.page = sibling
      tag.expand
    end
  end

  desc %{
    Page attribute tags inside of this tag refer to the current child. This is occasionally
    useful if you are inside of another tag (like &lt;r:find&gt;) and need to refer back to the
    current child.

    *Usage:*

    <pre><code><r:children:each>
      <r:find path="/news">
        <r:title /> and <r:child><r:title /></r:child>
      </r:find>
    </r:children:each>
    </code></pre>
  }
  tag 'children:each:child' do |tag|
    tag.locals.page = tag.locals.child
    tag.expand
  end
  
  desc %{
    Renders the tag contents only if the current page is the first child in the
    context of a @<r:children:each>@ tag. In a paginated list, that is the first
    child on each page of the list.

    *Usage:*

    <pre><code><r:children:each>
      <r:if_first>
        ...
      </r:if_first>
    </r:children:each>
    </code></pre>
  }
  tag 'children:each:if_first' do |tag|
    tag.expand if tag.locals.first_child
  end

  
  desc %{
    Renders the tag contents unless the current page is the first child in the
    context of a @<r:children:each>@ tag.

    *Usage:*

    <pre><code><r:children:each>
      <r:unless_first>
        ...
      </r:unless_first>
    </r:children:each>
    </code></pre>
  }
  tag 'children:each:unless_first' do |tag|
    tag.expand unless tag.locals.first_child
  end
  
  desc %{
    Renders the tag contents only if the current page is the last child in the
    context of a @<r:children:each>@ tag. In a paginated list, that is the last
    child on each page of the list.

    *Usage:*

    <pre><code><r:children:each>
      <r:if_last>
        ...
      </r:if_last>
    </r:children:each>
    </code></pre>
  }
  tag 'children:each:if_last' do |tag|
    tag.expand if tag.locals.last_child
  end

  
  desc %{
    Renders the tag contents unless the current page is the last child in the
    context of a @<r:children:each>@ tag. Useful for putting something between the
    children, such as a comma.

    *Usage:*

    <pre><code><r:children:each>
      <r:link /><r:unless_last>, </r:unless_last>
    </r:children:each>
    </code></pre>
  }
  tag 'children:each:unless_last' do |tag|
    tag.expand unless tag.locals.last_child
  end
  
  desc %{
    Renders the tag contents only if they differ from the previous header. This is
    extremely useful for rendering date headers for a list of child pages: the
    example shows each year once, above its pages.

    If you would like to use several header blocks you may use the @name@ attribute to
    name the header. When a header is named it will not restart until another header of
    the same name is different.

    Using the @restart@ attribute you can cause other named headers to restart when the
    present header changes. Simply specify the names of the other headers in a semicolon
    separated list. For example, a year header would restart a month header, so that
    January is shown again in a new year.

    *Usage:*

    <pre><code><r:children:each by="published_at">
      <r:header [name="header_name"] [restart="name1[;name2;...]"]>
        <h2><r:date format="%Y" /></h2>
      </r:header>
      <r:link />
    </r:children:each>
    </code></pre>
  }
  tag 'children:each:header' do |tag|
    previous_headers = tag.locals.previous_headers
    name = tag.attr['name'] || :unnamed
    restart = (tag.attr['restart'] || '').split(';')
    header = tag.expand
    unless header == previous_headers[name]
      previous_headers[name] = header
      unless restart.empty?
        restart.each do |n|
          previous_headers[n] = nil
        end
      end
      header
    end
  end

  desc %{
    Page attribute tags inside this tag refer to the parent of the current page:
    the page directly above it. Renders nothing if there is no parent.

    *Usage:*

    <pre><code><r:parent>...</r:parent></code></pre>
  }
  tag "parent" do |tag|
    parent = tag.locals.page.parent
    tag.locals.page = parent
    tag.expand if parent
  end

  desc %{
    Renders the contained elements only if the current contextual page has a parent, i.e.
    is not the root page.

    *Usage:*
    
    <pre><code><r:if_parent>...</r:if_parent></code></pre>
  }
  tag "if_parent" do |tag|
    parent = tag.locals.page.parent
    tag.expand if parent
  end

  desc %{
    Renders the contained elements only if the current contextual page has no parent, i.e.
    is the root page.

    *Usage:*
    
    <pre><code><r:unless_parent>...</r:unless_parent></code></pre>
  }
  tag "unless_parent" do |tag|
    parent = tag.locals.page.parent
    tag.expand unless parent
  end

  desc %{
    Renders the contained elements only if the current contextual page has one or
    more child pages. Only published children count, unless @status@ is given,
    which works as on @<r:children:each>@. @status="all"@ includes all non-virtual
    pages regardless of status.

    *Usage:*

    <pre><code><r:if_children [status="published"]>...</r:if_children></code></pre>
  }
  tag "if_children" do |tag|
    children = tag.locals.page.children.where(children_find_options(tag)[:conditions]).count
    tag.expand if children > 0
  end

  desc %{
    Renders the contained elements only if the current contextual page has no
    children. Only published children count, unless @status@ is given, which works
    as on @<r:children:each>@. @status="all"@ includes all non-virtual pages
    regardless of status.

    *Usage:*

    <pre><code><r:unless_children [status="published"]>...</r:unless_children></code></pre>
  }
  tag "unless_children" do |tag|
    children = tag.locals.page.children.where(children_find_options(tag)[:conditions]).count
    tag.expand unless children > 0
  end
  
  desc %{
    Brings together several pages, given by their paths in the @paths@ attribute or
    by their ids in the @ids@ attribute, separated by semicolons. Use
    @<r:children>@ inside it to list all their children as one list, such as a
    single feed of many different sections, or @<r:each>@ to go through the pages
    themselves.

    If @ids@ is given, @paths@ is ignored. Pages that can't be found, or that
    aren't published, are left out.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2; /section3"> ... </r:aggregate>
    <r:aggregate ids="4; 6; 7"> ... </r:aggregate></code></pre>
  }
  tag "aggregate" do |tag|
    required_attr(tag, 'paths', 'urls', 'ids')
    pages = if tag.attr['ids']
      page_ids_attr(tag, 'ids').map { |id| find_published_page_by_id(id) }
    else
      paths = (tag.attr['paths']||tag.attr["urls"]).split(";").map(&:strip).reject(&:blank?).map { |u| clean_path u }
      paths.map { |u| Page.find_by_path(u) }
    end
    tag.locals.parent_ids = pages.select { |page| page_found?(page) }.map(&:id)
    tag.expand
  end
  
  desc %{
    Cycles through each of the aggregated pages. Inside this tag all page attribute
    tags refer to that page, and @<r:children>@ to its own children. The pages come
    in the order their paths or ids were given, unless @by@ or @order@ is set, which
    work as on @<r:children:each>@.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2; /section3">
      <r:each [by="title"] [order="asc|desc"]> ... </r:each>
    </r:aggregate></code></pre>
  }
  tag "aggregate:each" do |tag|
    aggregates = []
    pages = Page.where(id: tag.locals.parent_ids)
    tag.locals.aggregated_pages = if tag.attr['by'] || tag.attr['order']
      pages.reorder(children_find_options(tag)[:order], :id).to_a
    else
      by_id = pages.index_by(&:id)
      tag.locals.parent_ids.filter_map { |id| by_id[id] }
    end
    tag.locals.aggregated_pages.each do |aggregate_page|
      tag.locals.page = aggregate_page
      aggregates << tag.expand
    end
    aggregates.flatten.join('')
  end
  
  desc %{
    Gives access to the children of one aggregated page, inside
    @<r:aggregate:each>@.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2">
      <r:each>
        <h2><r:title /></h2>
        <r:children:each><r:link /></r:children:each>
      </r:each>
    </r:aggregate></code></pre>
  }
  tag "aggregate:each:children" do |tag|
    tag.locals.children = tag.locals.page.children
    tag.expand
  end
  
  desc %{
    Cycles through the children of one aggregated page, inside
    @<r:aggregate:each>@. Takes the same attributes as @<r:children:each>@,
    including @paginated="true"@.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2">
      <r:each>
        <r:children:each [by="title"] [limit="5"]> ... </r:children:each>
      </r:each>
    </r:aggregate></code></pre>
  }
  tag "aggregate:each:children:each" do |tag|
    render_children_with_pagination(tag)
  end
  
  desc %{
    Gives access to the children of all the aggregated pages, as one list. Use it
    around @<r:count />@, @<r:each>@, @<r:first>@ and @<r:last>@, or join their
    names to it, as in @<r:children:each>@.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2; /section3">
      <r:children> ... </r:children>
    </r:aggregate></code></pre>
  }
  tag "aggregate:children" do |tag|
    tag.expand
  end
  
  desc %{
    Renders the total number of children of the aggregated pages. Accepts the same
    @status@ attribute as @<r:children:count />@.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2; /section3">
      <r:children:count />
    </r:aggregate></code></pre>
  }
  tag "aggregate:children:count" do |tag|
    options = aggregate_children(tag)
    apply_find_options(Page, options).count
  end
  desc %{
    Renders the contained block for each child of the aggregated pages, as one
    list. Accepts the same options as the plain @<r:children:each>@. The children
    have different parents, so they are listed by @published_at@ unless @by@ is
    given.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2; /section3">
      <r:children:each>
        ...
      </r:children:each>
    </r:aggregate></code></pre>
  }
  tag "aggregate:children:each" do |tag|
    render_children_with_pagination(tag, :aggregate => true)
  end
  
  desc %{
    Renders its contents for the first of all the aggregated pages' children.
    Accepts the same @by@, @order@ and @status@ attributes as
    @<r:aggregate:children:each>@.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2; /section3">
      <r:children:first>
        ...
      </r:children:first>
    </r:aggregate></code></pre>
  }
  tag "aggregate:children:first" do |tag|
    options = aggregate_children(tag)
    children = apply_find_options(Page, options)
    if first = children.first
      tag.locals.page = first
      tag.expand
    end
  end
  
  desc %{
    Renders its contents for the last of all the aggregated pages' children.
    Accepts the same @by@, @order@ and @status@ attributes as
    @<r:aggregate:children:each>@.

    *Usage:*

    <pre><code><r:aggregate paths="/section1; /section2; /section3">
      <r:children:last>
        ...
      </r:children:last>
    </r:aggregate></code></pre>
  }
  tag "aggregate:children:last" do |tag|
    options = aggregate_children(tag)
    children = apply_find_options(Page, options)
    if last = children.last
      tag.locals.page = last
      tag.expand
    end
  end

  desc %{
    Gives access to the current page's grandchildren: the children of its
    children, collected into one list. The tags inside work like the
    @<r:children>@ tags and take the same @by@, @order@, @status@, @limit@,
    @offset@ and pagination attributes. Grandchildren come from several
    parents, so they are listed by @published_at@ unless @by@ is given.

    *Usage:*

    <pre><code><r:grandchildren>
      <r:each [by="published_at"] [order="desc"] [limit="10"]>...</r:each>
    </r:grandchildren></code></pre>
  }
  tag 'grandchildren' do |tag|
    tag.locals.parent_ids = tag.locals.page.children.ids
    tag.expand
  end

  desc %{
    Renders the number of grandchildren. Takes the same @status@ attribute as
    @<r:children:count>@.

    *Usage:*

    <pre><code><r:grandchildren:count /></code></pre>
  }
  tag 'grandchildren:count' do |tag|
    apply_find_options(Page, aggregate_children(tag)).count
  end

  desc %{
    Renders the contained elements for the first grandchild. Takes the same
    ordering attributes as @<r:grandchildren:each>@.

    *Usage:*

    <pre><code><r:grandchildren:first>...</r:grandchildren:first></code></pre>
  }
  tag 'grandchildren:first' do |tag|
    if first = apply_find_options(Page, aggregate_children(tag)).first
      tag.locals.page = first
      tag.expand
    end
  end

  desc %{
    Renders the contained elements for the last grandchild. Takes the same
    ordering attributes as @<r:grandchildren:each>@.

    *Usage:*

    <pre><code><r:grandchildren:last>...</r:grandchildren:last></code></pre>
  }
  tag 'grandchildren:last' do |tag|
    if last = apply_find_options(Page, aggregate_children(tag)).last
      tag.locals.page = last
      tag.expand
    end
  end

  desc %{
    Renders the contained elements for each grandchild. Takes the same
    attributes as @<r:children:each>@, including @paginated="true"@, and the
    same tags inside: @child@, @if_first@, @unless_first@, @if_last@,
    @unless_last@ and @header@.

    *Usage:*

    <pre><code><r:grandchildren:each [offset="number"] [limit="number"]
     [by="published_at|updated_at|created_at|slug|title"]
     [order="asc|desc"]
     [status="draft|reviewed|published|hidden|all"]
     [paginated="true"]
     [per_page="number"]
     >
     ...
    </r:grandchildren:each>
    </code></pre>
  }
  tag 'grandchildren:each' do |tag|
    render_children_with_pagination(tag, :aggregate => true)
  end

  # Inside grandchildren:each, the same helper tags as inside children:each.
  %w[child if_first unless_first if_last unless_last header].each do |name|
    desc %{
      Works as @<r:children:each:#{name}>@, inside @<r:grandchildren:each>@.
    }
    tag "grandchildren:each:#{name}" do |tag|
      send("tag:children:each:#{name}", tag)
    end
  end

  desc %{
    Renders the contained elements only if the current page has one or more
    grandchildren. The @status@ attribute limits the status of the
    grandchildren counted, as on @<r:if_children>@; the default is
    @"published"@.

    *Usage:*

    <pre><code><r:if_grandchildren [status="published"]>...</r:if_grandchildren></code></pre>
  }
  tag 'if_grandchildren' do |tag|
    tag.expand if grandchildren_count(tag) > 0
  end

  desc %{
    Renders the contained elements only if the current page has no
    grandchildren. Takes the same @status@ attribute as
    @<r:if_grandchildren>@.

    *Usage:*

    <pre><code><r:unless_grandchildren [status="published"]>...</r:unless_grandchildren></code></pre>
  }
  tag 'unless_grandchildren' do |tag|
    tag.expand unless grandchildren_count(tag) > 0
  end

  desc %{
    Renders the next of the values given each time it is used, starting again after
    the last one. Useful for giving the rows of a list alternating classes.

    Without @values@ it renders a number that goes up by one each time, from 0 or
    from the number in the @start@ attribute.

    * @values@ is the list to go through, separated by commas
    * @start@ is the value to begin with, which must be one of the @values@ if they are given
    * @reset="true"@ goes back to the first value, or to 0
    * @name@ keeps several cycles on one page apart; the default is @cycle@

    *Usage:*

    <pre><code><r:cycle [values="first, second, third"] [reset="true|false"] [name="cycle"] [start="second"] /></code></pre>
    <pre><code><r:cycle start="3" /></code></pre>
    <pre><code><r:children:each>
      <li class="<r:cycle values="odd, even" />"><r:link /></li>
    </r:children:each></code></pre>
  }
  tag 'cycle' do |tag|
    cycle = (tag.globals.cycle ||= {})
    if tag.attr['values']
      values = tag.attr['values'].split(",").collect(&:strip)
    end
    start = tag.attr['start']
    cycle_name = tag.attr['name'] || 'cycle'
    if values
      if start
        current_index = (cycle[cycle_name] ||= values.index(start) || 0)
      else
        current_index = (cycle[cycle_name] ||=  0)
      end
      current_index = 0 if tag.attr['reset'] == 'true'
      cycle[cycle_name] = (current_index + 1) % values.size
      values[current_index]
    else
      cycle[cycle_name] ||= (start.presence || 0).to_i
      cycle[cycle_name] = 0 if tag.attr['reset'] == 'true'
      output = cycle[cycle_name]
      cycle[cycle_name] += 1
      output
    end
  end

  desc %{
    Renders the main content of a page. Use the @part@ attribute to select a specific
    page part. By default the @part@ attribute is set to @body@. Renders nothing if
    the page has no such part.

    Set @inherit="true"@ to use the part of the nearest page above that has one, if
    the current page doesn't. By default @inherit@ is set to @false@.

    Tags in an inherited part refer to the current page. Set @contextual="false"@ to
    make them refer to the page the part came from. By default @contextual@ is set
    to @true@.

    *Usage:*

    <pre><code><r:content [part="part_name"] [inherit="true|false"] [contextual="true|false"] /></code></pre>
  }
  tag 'content' do |tag|
    page = tag.locals.page
    part_name = tag_part_name(tag)
    # Prevent simple and deep recursive rendering of the same page part
    rendering_parts = (tag.locals.rendering_parts ||= Hash.new {|h,k| h[k] = []})
    if rendering_parts[page.id].include?(part_name)
      raise TagError.new(%{Recursion error: already rendering the `#{part_name}' part.})
    else
      rendering_parts[page.id] << part_name
    end
    inherit = boolean_attr_or_error(tag,'inherit',false)
    part_page = page
    if inherit
      while (part_page.part(part_name).nil? and (not part_page.parent.nil?)) do
        part_page = part_page.parent
      end
    end
    contextual = boolean_attr_or_error(tag,'contextual', true)
    part = part_page.part(part_name)
    tag.locals.page = part_page unless contextual
    result = tag.globals.page.render_snippet(part) unless part.nil?
    rendering_parts[page.id].delete(part_name)
    result
  end

  desc %{
    Renders the contained elements if all of the listed parts exist on a page.
    By default the @part@ attribute is set to @body@, but you may list more than one
    part by separating them with a comma. A part exists even if it is empty.

    Set @inherit="true"@ to look for each part on the pages above too. By default
    @inherit@ is set to @false@.

    When listing more than one part, set @find="any"@ to render the contained
    elements if any of the listed parts is found. By default the @find@ attribute is
    set to @all@.

    *Usage:*

    <pre><code><r:if_content [part="part_name, other_part"] [inherit="true"] [find="any"]>...</r:if_content></code></pre>
  }
  tag 'if_content' do |tag|
    part_name = tag_part_name(tag)
    parts_arr = part_name.split(',')
    inherit = boolean_attr_or_error(tag, 'inherit', 'false')
    find = attr_or_error(tag, :attribute_name => 'find', :default => 'all', :values => 'any, all')
    expandable = true
    one_found = false
    parts_arr.each do |name|
      part_page = tag.locals.page
      name.strip!
      if inherit
        while (part_page.part(name).nil? and (not part_page.parent.nil?)) do
          part_page = part_page.parent
        end
      end
      expandable = false if part_page.part(name).nil?
      one_found ||= true if !part_page.part(name).nil?
    end
    expandable = true if (find == 'any' and one_found)
    tag.expand if expandable
  end

  desc %{
    The opposite of the @if_content@ tag. Renders the contained elements unless all
    of the listed parts exist, so it renders them if any is missing. By default the
    @part@ attribute is set to @body@.

    Set @inherit="true"@ to look for each part on the pages above too. By default
    @inherit@ is set to @false@.

    When listing more than one part, set @find="any"@ to render the contained
    elements only if none of the listed parts is found. By default the @find@
    attribute is set to @all@.

    *Usage:*

    <pre><code><r:unless_content [part="part_name, other_part"] [inherit="true"] [find="any"]>...</r:unless_content></code></pre>
  }
  tag 'unless_content' do |tag|
    part_name = tag_part_name(tag)
    parts_arr = part_name.split(',')
    inherit = boolean_attr_or_error(tag, 'inherit', false)
    find = attr_or_error(tag, :attribute_name => 'find', :default => 'all', :values => 'any, all')
    expandable, all_found = true, true
    parts_arr.each do |name|
      part_page = tag.locals.page
      name.strip!
      if inherit
        while (part_page.part(name).nil? and (not part_page.parent.nil?)) do
          part_page = part_page.parent
        end
      end
      expandable = false if !part_page.part(name).nil?
      all_found = false if part_page.part(name).nil?
    end
    if all_found == false and find == 'all'
      expandable = true
    end
    tag.expand if expandable
  end

  desc %{
    Renders the contained elements only if the page's path matches the regular expression
    given in the @matches@ attribute. If the @ignore_case@ attribute is set to false, the
    match is case sensitive. By default, @ignore_case@ is set to true.

    The expression can match any part of the path. Begin it with @^@ to match from the
    start, and end it with @$@ to match to the end. The example is for @/news/@ and every
    page below it.

    *Usage:*

    <pre><code><r:if_path matches="^/news/" [ignore_case="true|false"]>...</r:if_path></code></pre>
  }
  tag 'if_path' do |tag|
    required_attr(tag,'matches')
    regexp = build_regexp_for(tag, 'matches')
    unless tag.locals.page.path.match(regexp).nil?
       tag.expand
    end
  end
  deprecated_tag 'if_url', :substitute => 'if_path', :deadline => '1.2'

  desc %{
    The opposite of the @if_path@ tag: renders the contained elements unless the
    page's path matches the regular expression in the @matches@ attribute.

    *Usage:*

    <pre><code><r:unless_path matches="^/news/" [ignore_case="true|false"]>...</r:unless_path></code></pre>
  }
  tag 'unless_path' do |tag|
    required_attr(tag, 'matches')
    regexp = build_regexp_for(tag, 'matches')
    if tag.locals.page.path.match(regexp).nil?
        tag.expand
    end
  end
  deprecated_tag 'unless_url', :substitute => 'unless_path', :deadline => '1.2'

  desc %{
    Renders the contained elements if the current contextual page is either the page
    being shown or one of its ancestors: its parent, its parent's parent and so on.

    This is typically used inside another tag (like &lt;r:children:each&gt;) to add
    conditional mark-up if the child element is the page being shown or is above it,
    such as to highlight a section in a menu.

    *Usage:*

    <pre><code><r:if_ancestor_or_self>...</r:if_ancestor_or_self></code></pre>
  }
  tag "if_ancestor_or_self" do |tag|
    tag.expand if (tag.globals.page.ancestors + [tag.globals.page]).include?(tag.locals.page)
  end

  desc %{
    Renders the contained elements unless the current contextual page is either the
    page being shown or one of its ancestors: its parent, its parent's parent and so
    on.

    This is typically used inside another tag (like &lt;r:children:each&gt;) to add
    conditional mark-up unless the child element is the page being shown or is above
    it.

    *Usage:*

    <pre><code><r:unless_ancestor_or_self>...</r:unless_ancestor_or_self></code></pre>
  }
  tag "unless_ancestor_or_self" do |tag|
    tag.expand unless (tag.globals.page.ancestors + [tag.globals.page]).include?(tag.locals.page)
  end

  desc %{
    Renders the contained elements if the current contextual page is either the actual page or one of its descendants.

    This is typically used inside another tag (like &lt;r:children:each&gt;) to add conditional mark-up if the child element is the current page or is below it.

    *Usage:*

    <pre><code><r:if_descendant_or_self>...</r:if_descendant_or_self></code></pre>
  }
  tag "if_descendant_or_self" do |tag|
    tag.expand if (tag.locals.page.ancestors + [tag.locals.page]).include?(tag.globals.page)
  end

  desc %{
    Renders the contained elements unless the current contextual page is either the actual page or one of its descendants.

    This is typically used inside another tag (like &lt;r:children:each&gt;) to add conditional mark-up unless the child element is the current page or is below it.

    *Usage:*

    <pre><code><r:unless_descendant_or_self>...</r:unless_descendant_or_self></code></pre>
  }
  tag "unless_descendant_or_self" do |tag|
    tag.expand unless (tag.locals.page.ancestors + [tag.locals.page]).include?(tag.globals.page)
  end

  desc %{
    Renders the contained elements if the current contextual page is also the page
    being shown.

    This is typically used inside another tag (like &lt;r:children:each&gt;) to add
    conditional mark-up if the child element is the page being shown.

    *Usage:*

    <pre><code><r:if_self>...</r:if_self></code></pre>
  }
  tag "if_self" do |tag|
    tag.expand if tag.locals.page == tag.globals.page
  end

  desc %{
    Renders the contained elements unless the current contextual page is also the page
    being shown.

    This is typically used inside another tag (like &lt;r:children:each&gt;) to add
    conditional mark-up unless the child element is the page being shown.

    *Usage:*

    <pre><code><r:unless_self>...</r:unless_self></code></pre>
  }
  tag "unless_self" do |tag|
    tag.expand unless tag.locals.page == tag.globals.page
  end

  desc %{
    Renders the name of the user who created the current page, or nothing if that
    isn't known.

    *Usage:*

    <pre><code><r:author /></code></pre>
  }
  tag 'author' do |tag|
    page = tag.locals.page
    if author = page.created_by
      author.name
    end
  end

  desc %{
    Renders the address of the Gravatar of the author of the current page, or of the
    user named in the @name@ attribute. It is only the address, so put it in an
    image tag. Users without a Gravatar get Radiant's default picture.

    @rating@ is the highest rating to allow, @G@ by default. @size@ is the width and
    height, 32 pixels by default.

    *Usage:*

    <pre><code><img src="<r:gravatar />" alt="<r:author />" /></code></pre>

    or

    <pre><code><r:gravatar [name="User Name"]
        [rating="G | PG | R | X"]
        [size="32px"] /></code></pre>
  }
  tag 'gravatar' do |tag|
    name = tag.attr['name']
    rating = (tag.attr['rating'] || 'G')
    size = (tag.attr['size'] || '32px').to_i
    user = name ? User.find_by(name: name) : tag.locals.page.created_by
    email = user&.email.to_s.strip.downcase
    # The default picture comes in three sizes.
    local_size = [32, 64, 96].find { |width| width >= size } || 96
    local_avatar_url = ActionController::Base.helpers.asset_path("admin/avatar_#{local_size}x#{local_size}.png")

    if email.blank?
      local_avatar_url
    else
      # Gravatar shows the default picture for an email it doesn't know.
      default_avatar_url = "#{request.protocol}#{request.host_with_port}#{local_avatar_url}"
      "//gravatar.com/avatar/#{Digest::MD5.hexdigest(email)}?rating=#{rating}&size=#{size}&default=#{CGI.escape(default_avatar_url)}"
    end
  end

  desc %{
    Renders a date of the current page: by default when it was published, or created
    if it hasn't been. The @for@ attribute selects which date to render. Valid options
    are @published_at@, @created_at@, @updated_at@, and @now@. @now@ will render the
    current date/time, regardless of the page.

    The @format@ attribute uses the same formatting codes as the Ruby @strftime@
    function. By default it's set to @%A, %B %d, %Y@, such as Monday, July 05, 2027.
    Some useful codes:

    * @%A@ and @%a@: the day of the week, in full and short
    * @%d@ and @%-d@: the day of the month, as 05 and 5
    * @%B@, @%b@ and @%m@: the month, in full, short and as a number
    * @%Y@: the year
    * @%H:%M@: the time on a 24-hour clock

    You may also use the string @rfc1123@ as a shortcut for
    @%a, %d %b %Y %H:%M:%S GMT@ (non-localized), or the name of one of the
    language's own date formats, such as @short@ or @long@.

    *Usage:*

    <pre><code><r:date [format="%A, %B %d, %Y"] [for="published_at"] /></code></pre>
  }
  tag 'date' do |tag|
    page = tag.locals.page
    format = (tag.attr['format'] || '%A, %B %d, %Y')
    time_attr = tag.attr['for']
    date = if time_attr
      case
      when time_attr == 'now'
        Time.zone.now
      when Page.date_column_names.include?(time_attr)
        page[time_attr]
      else
        raise TagError, "Invalid value for 'for' attribute."
      end
    else
      page.published_at || page.created_at
    end
    case format
    when 'rfc1123'
      CGI.rfc1123_date(date.to_time)
    else
      @i18n_date_format_keys ||= (I18n.config.backend.send(:translations)[I18n.locale][:date][:formats].keys rescue [])
    format = @i18n_date_format_keys.include?(format.to_sym) ? format.to_sym : format
      I18n.l date, :format => format
    end
  end

  desc %{
    Renders the contained elements only if the page's date is earlier than
    the date in the @than@ attribute. @than@ takes any date Ruby can read,
    such as @2017-08-01@ or @August 1 2017@, or @now@/@today@. Dates are
    compared as whole days in the site's time zone.

    The @date@ attribute (or @for@, as on @<r:date>@) chooses which of the
    page's dates to compare: @published_at@, @created_at@ or @updated_at@.
    By default it is when the page was published, or created if it hasn't
    been. Set @or_equal="true"@ to include the same day.

    *Usage:*

    <pre><code><r:if_date_earlier than="August 1 2017" [date="published_at"] [or_equal="true"]>...</r:if_date_earlier></code></pre>
  }
  tag 'if_date_earlier' do |tag|
    tag.expand if compare_page_date(tag, :earlier)
  end

  desc %{
    Renders the contained elements unless the page's date is earlier than
    the date in the @than@ attribute. Takes the same attributes as
    @<r:if_date_earlier>@.

    *Usage:*

    <pre><code><r:unless_date_earlier than="today" [date="published_at"] [or_equal="true"]>...</r:unless_date_earlier></code></pre>
  }
  tag 'unless_date_earlier' do |tag|
    tag.expand unless compare_page_date(tag, :earlier)
  end

  desc %{
    Renders the contained elements only if the page's date is later than
    the date in the @than@ attribute. Takes the same attributes as
    @<r:if_date_earlier>@.

    *Usage:*

    <pre><code><r:if_date_later than="2017-08-01" [date="published_at"] [or_equal="true"]>...</r:if_date_later></code></pre>
  }
  tag 'if_date_later' do |tag|
    tag.expand if compare_page_date(tag, :later)
  end

  desc %{
    Renders the contained elements unless the page's date is later than
    the date in the @than@ attribute. Takes the same attributes as
    @<r:if_date_earlier>@.

    *Usage:*

    <pre><code><r:unless_date_later than="today" [date="published_at"] [or_equal="true"]>...</r:unless_date_later></code></pre>
  }
  tag 'unless_date_later' do |tag|
    tag.expand unless compare_page_date(tag, :later)
  end

  desc %{
    Renders a link to the page. When used as a single tag it uses the page's title
    for the link name. When used as a double tag the part in between both tags will
    be used as the link text. The link tag passes all other attributes over to the HTML
    @a@ tag. This is very useful for passing attributes like the @class@ attribute
    or @id@ attribute. If the @anchor@ attribute is passed to the tag it will
    append a pound sign (<code>#</code>) followed by the value of the attribute to
    the @href@ attribute of the HTML @a@ tag, so that the link goes to that place on
    the page.

    *Usage:*

    <pre><code><r:link [anchor="name"] [other attributes...] /></code></pre>

    or

    <pre><code><r:link [anchor="name"] [other attributes...]>link text here</r:link></code></pre>
  }
  tag 'link' do |tag|
    options = tag.attr.dup
    anchor = options['anchor'] ? "##{options.delete('anchor')}" : ''
    attributes = options.inject('') { |s, (k, v)| s << %{#{k.downcase}="#{v}" } }.strip
    attributes = " #{attributes}" unless attributes.empty?
    text = tag.double? ? tag.expand : tag.render('title')
    %{<a href="#{tag.render('path')}#{anchor}"#{attributes}>#{text}</a>}
  end

  desc %{
    Renders a trail of breadcrumbs to the current page, starting with the home page.
    Each page above it is a link, and the page itself is plain text. The @separator@
    attribute specifies the HTML fragment that is inserted between each of the
    breadcrumbs. By default it is set to @>@ with a space each side.

    Set @nolinks="true"@ to render the breadcrumbs in plain text, without any links
    (useful in the page's @title@ element). Set @noself="true"@ to omit the current
    page (useful in page headers).

    *Usage:*

    <pre><code><r:breadcrumbs [separator="separator_string"] [nolinks="true"] [noself="true"] /></code></pre>
  }
  tag 'breadcrumbs' do |tag|
    page = tag.locals.page
    nolinks = (tag.attr['nolinks'] == 'true')
    noself = (tag.attr['noself'] == 'true')
    breadcrumbs = []
    breadcrumbs.unshift page.breadcrumb unless noself
    page.ancestors.each do |ancestor|
      tag.locals.page = ancestor
      if nolinks
        breadcrumbs.unshift tag.render('breadcrumb')
      else
        breadcrumbs.unshift %{<a href="#{tag.render('path')}">#{tag.render('breadcrumb')}</a>}
      end
    end
    separator = tag.attr['separator'] || ' &gt; '
    breadcrumbs.join(separator)
  end

  desc %{
    Inside this tag all page related tags refer to the child of the current contextual page that has the same slug as the actual page. Renders nothing if there is no such published page.

    This links pages in two parts of a site that have the same slugs. On /fruits/apples, this shows the title of /recipes/apples:

    *Usage:*

    <pre><code><r:find path="/recipes"><r:child_with_corresponding_slug><r:title /></r:child_with_corresponding_slug></r:find></code></pre>
  }
  tag "child_with_corresponding_slug" do |tag|
    child = tag.locals.page.children.find_by(slug: tag.globals.page.slug)
    if child&.published? && !child.virtual?
      tag.locals.page = child
      tag.expand
    end
  end

  desc %{
    Inside this tag all page related tags refer to the page found at the @path@
    attribute, or with the id given in the @id@ attribute. If @id@ is given, @path@
    is ignored. Renders nothing if no published page is found.

    A path beginning with a slash starts from the home page. Any other path starts
    from the current page: @archive@ is the page with that slug below it, and
    @../contact@ is one beside it.

    *Usage:*

    <pre><code><r:find path="value_to_find">...</r:find>
    <r:find id="12">...</r:find></code></pre>
  }
  tag 'find' do |tag|
    required_attr(tag,'path','url','id')
    found = if tag.attr['id']
      find_published_page_by_id(page_id_attr(tag, 'id'))
    else
      path = tag.attr['path'] || tag.attr['url']
      Page.find_by_path(absolute_path_for(tag.locals.page.path, path))
    end
    if page_found?(found)
      tag.locals.page = found
      tag.expand
    end
  end

  desc %{
    Renders the id of the current page. A page keeps its id when its title, slug or
    parent changes, so tags that take an id, such as @<r:find>@, still find it.

    *Usage:*

    <pre><code><r:id /></code></pre>
  }
  tag 'id' do |tag|
    tag.locals.page.id.to_s
  end

  desc %{
    Renders the contained elements only if the current page's id is one of
    the ids in the @in@ attribute, separated by commas.

    *Usage:*

    <pre><code><r:if_id in="4, 6, 7">...</r:if_id></code></pre>
  }
  tag 'if_id' do |tag|
    tag.expand if page_ids_attr(tag, 'in').include?(tag.locals.page.id)
  end

  desc %{
    Renders the contained elements unless the current page's id is one of the
    ids in the @in@ attribute, separated by commas.

    *Usage:*

    <pre><code><r:unless_id in="4, 6, 7">...</r:unless_id></code></pre>
  }
  tag 'unless_id' do |tag|
    tag.expand unless page_ids_attr(tag, 'in').include?(tag.locals.page.id)
  end

  desc %{
    Randomly renders one of the options specified by the @option@ tags, chosen again
    each time the page is rendered. Radiant caches pages, so visitors see the same
    option until the page is rendered again.

    *Usage:*

    <pre><code><r:random>
      <r:option>...</r:option>
      <r:option>...</r:option>
      ...
    </r:random>
    </code></pre>
  }
  tag 'random' do |tag|
    tag.locals.random = []
    tag.expand
    options = tag.locals.random
    option = options[rand(options.size)]
    option if option
  end
  desc %{
    One of the options @<r:random>@ chooses from. Only the chosen one is shown.

    *Usage:*

    <pre><code><r:random>
      <r:option>...</r:option>
      <r:option>...</r:option>
    </r:random>
    </code></pre>
  }
  tag 'random:option' do |tag|
    items = tag.locals.random
    items << tag.expand
  end

  desc %{
    Nothing inside a set of hide tags is rendered. Useful for notes to other
    editors, or for taking something off a page for a while: unlike an HTML comment,
    it isn't in the page visitors are sent.

    *Usage:*

    <pre><code><r:hide>...</r:hide></code></pre>
  }
  tag 'hide' do |tag|
  end

  desc %{
    Escapes the characters that mean something in HTML, such as angle brackets, so
    that the contents are shown as text. Useful for showing HTML code on a page, or
    for putting a title with an ampersand in a feed.

    *Usage:*

    <pre><code><r:escape_html>...</r:escape_html></code></pre>
  }
  tag "escape_html" do |tag|
    CGI.escapeHTML(tag.expand)
  end

  desc %{
    Renders a list of links, such as a menu. The @paths@ attribute lists them,
    separated by @|@, each as a title, a colon and a path. The tags inside say how to
    render a link in each of three states:

    * @normal@ is for a link to any other page. It must be given
    * @here@ is for a link to the page being shown. Without it, @selected@ is used
    * @selected@ is for a link whose path the address of the page being shown begins with, such as its section. Without it, @normal@ is used

    Every address begins with @/@, so a link to the home page is always @selected@
    or @here@.

    Inside those, @title@ and @path@ are the link's own, and @if_first@,
    @unless_first@, @if_last@ and @unless_last@ depend on where it is in the list.
    The @between@ tag specifies what should be inserted in between each of the links,
    a space by default.

    *Usage:*

    <pre><code><r:navigation paths="Title: path | Title: path | ...">
      <r:normal><a href="<r:path />"><r:title /></a></r:normal>
      <r:here><strong><r:title /></strong></r:here>
      <r:selected><strong><a href="<r:path />"><r:title /></a></strong></r:selected>
      <r:between> | </r:between>
    </r:navigation>
    </code></pre>
  }
  tag 'navigation' do |tag|
    hash = tag.locals.navigation = {}
    tag.expand
    raise TagError.new("`navigation' tag must include a `normal' tag") unless hash.has_key? :normal
    warn_of_deprecation("The 'urls' attribute of the r:navigation tag has been deprecated in favour of 'paths'. Please update your site.") if tag.attr['urls']
    result = []
    pairs = (tag.attr['paths']||tag.attr['urls']).to_s.split('|').map do |pair|
      parts = pair.split(':')
      value = parts.pop
      key = parts.join(':')
      [key.strip, value.strip]
    end
    pairs.each_with_index do |(title, path), i|
      compare_path = remove_trailing_slash(path)
      page_path = remove_trailing_slash(self.path)
      hash[:title] = title
      hash[:path] = path
      tag.locals.first_child = i == 0
      tag.locals.last_child = i == pairs.length - 1
      case page_path
      when compare_path
        result << (hash[:here] || hash[:selected] || hash[:normal]).call
      when Regexp.compile( '^' + Regexp.quote(path))
        result << (hash[:selected] || hash[:normal]).call
      else
        result << hash[:normal].call
      end
    end
    between = hash.has_key?(:between) ? hash[:between].call : ' '
    result.reject { |i| i.blank? }.join(between)
  end
  {
    :normal => "How @<r:navigation>@ renders a link to any page but the one being shown, or a page above it.",
    :here => "How @<r:navigation>@ renders a link to the page being shown.",
    :selected => "How @<r:navigation>@ renders a link whose path the address of the page being shown begins with.",
    :between => "What @<r:navigation>@ puts between each of its links."
  }.each do |symbol, description|
    desc %{
      #{description}

      *Usage:*

      <pre><code><r:navigation paths="Title: path | Title: path | ...">
        #{"<r:normal>...</r:normal> " unless symbol == :normal}<r:#{symbol}>...</r:#{symbol}>
      </r:navigation></code></pre>
    }
    tag "navigation:#{symbol}" do |tag|
      hash = tag.locals.navigation
      hash[symbol] = tag.block
    end
  end
  [:title, :path].each do |symbol|
    desc %{
      Renders the #{symbol} of the link, as given in the @paths@ attribute of
      @<r:navigation>@.

      *Usage:*

      <pre><code><r:normal><a href="<r:path />"><r:title /></a></r:normal></code></pre>
    }
    tag "navigation:#{symbol}" do |tag|
      hash = tag.locals.navigation
      hash[symbol]
    end
  end
  tag "navigation:url" do |tag|
    hash = tag.locals.navigation
    warn_of_deprecation("The 'r:navigation:url' tag has been deprecated in favour of 'r:navigation:path'. Please update your site.")
    hash[:path]
  end

  desc %{
    Renders the contained elements if the link is the first in the
    @<r:navigation>@ list.

    *Usage:*

    <pre><code><r:normal><r:if_first>...</r:if_first></r:normal></code></pre>
  }
  tag 'navigation:if_first' do |tag|
    tag.expand if tag.locals.first_child
  end

  desc %{
    Renders the contained elements unless the link is the first in the
    @<r:navigation>@ list.

    *Usage:*

    <pre><code><r:normal><r:unless_first>...</r:unless_first></r:normal></code></pre>
  }
  tag 'navigation:unless_first' do |tag|
    tag.expand unless tag.locals.first_child
  end

  desc %{
    Renders the contained elements unless the link is the last in the
    @<r:navigation>@ list.

    *Usage:*

    <pre><code><r:normal><r:unless_last>...</r:unless_last></r:normal></code></pre>
  }
  tag 'navigation:unless_last' do |tag|
    tag.expand unless tag.locals.last_child
  end

  desc %{
    Renders the contained elements if the link is the last in the
    @<r:navigation>@ list.

    *Usage:*

    <pre><code><r:normal><r:if_last>...</r:if_last></r:normal></code></pre>
  }
  tag 'navigation:if_last' do |tag|
    tag.expand if tag.locals.last_child
  end

  desc %{
    Renders the contained elements only on the development site, where pages can be
    seen before they are published. That is the site at the address in the
    @dev.host@ setting or, if there is no such setting, at an address beginning with
    @dev.@.

    *Usage:*

    <pre><code><r:if_dev>...</r:if_dev></code></pre>
  }
  tag 'if_dev' do |tag|
    tag.expand if dev?(tag.globals.page.request)
  end

  desc %{
    The opposite of the @if_dev@ tag: renders the contained elements only on the live
    site.

    *Usage:*

    <pre><code><r:unless_dev>...</r:unless_dev></code></pre>
  }
  tag 'unless_dev' do |tag|
    tag.expand unless dev?(tag.globals.page.request)
  end

  desc %{
    Renders the status of the current page, such as Draft or Published. With the
    @downcase@ attribute it is all in lowercase.

    *Usage:*

    <pre><code><r:status [downcase="true"] /></code></pre>
  }
  tag 'status' do |tag|
    status = tag.locals.page.status.name
    return status.downcase if tag.attr['downcase']
    status
  end

  desc %{
    Renders the content of the current page's field given in the @name@ attribute, or
    nothing if the page has no such field. Fields are edited with the page's title.
    Write the name just as it is there, capitals included.

    *Usage:*

    <pre><code><r:field name="Keywords" /></code></pre>
  }
  tag 'field' do |tag|
    required_attr(tag,'name')
    tag.locals.page.field(tag.attr['name']).try(:content)
  end

  desc %{
    Renders the contained elements if the current page has the field given in the
    @name@ attribute, even if the field is empty.

    The tag also takes an optional @equals@ or @matches@ attribute; the elements are
    then rendered only if the field's content is the same as the given text, or
    matches the given regular expression. Capitals in the content don't matter
    unless @ignore_case="false"@ is given.

    *Usage:*

    <pre><code><r:if_field name="author" [equals|matches="John"] [ignore_case="true|false"]>...</r:if_field></code></pre>
  }
  tag 'if_field' do |tag|
    required_attr(tag,'name')
    field = tag.locals.page.field(tag.attr['name'])
    return '' if field.nil?
    tag.expand if case
      when (tag.attr['equals'] and tag.attr['ignore_case'] == 'false') then field.content == tag.attr['equals']
      when tag.attr['equals'] then field.content.downcase == tag.attr['equals'].downcase
      when tag.attr['matches'] then field.content =~ build_regexp_for(tag, 'matches')
      else field
    end
  end

  desc %{
    The opposite of @if_field@. Renders the contained elements unless the current page
    has the field given in the @name@ attribute. With the optional @equals@ or
    @matches@ attribute, they are rendered unless the field's content is the same as
    the given text, or matches the given regular expression. They are always rendered
    if the page has no such field.

    *Usage:*

    <pre><code><r:unless_field name="author" [equals|matches="John"] [ignore_case="true|false"]>...</r:unless_field></code></pre>
  }
  tag 'unless_field' do |tag|
    required_attr(tag,'name')
    field = tag.locals.page.field(tag.attr['name'])
    tag.expand unless case
      when (field and (tag.attr['equals'] and tag.attr['ignore_case'] == 'false')) then field.content == tag.attr['equals']
      when (field and tag.attr['equals']) then field.content.downcase == tag.attr['equals'].downcase
      when (field and tag.attr['matches']) then field.content =~ build_regexp_for(tag, 'matches')
      else field
    end
  end
  
  desc %{
    Gives access to the site's own details. It renders nothing itself; use it around
    @<r:title />@, @<r:host />@ and @<r:dev_host />@, or join their names to it, as in
    @<r:site:title />@.

    *Usage:*

    <pre><code><r:site>...</r:site></code></pre>
  }
  tag 'site' do |tag|
    tag.expand
  end
  desc %{
    Renders the site's title: the @site.title@ setting on the Settings tab.

    *Usage:*

    <pre><code><r:site:title /></code></pre>
  }
  tag "site:title" do |tag|
    Radiant::Config["site.title"]
  end
  desc %{
    Renders the site's host name, such as @www.example.com@: the @site.host@ setting on
    the Settings tab.

    *Usage:*

    <pre><code><r:site:host /></code></pre>
  }
  tag "site:host" do |tag|
    Radiant::Config["site.host"]
  end
  desc %{
    Renders the development site's host name, such as @dev.example.com@: the @dev.host@
    setting on the Settings tab.

    *Usage:*

    <pre><code><r:site:dev_host /></code></pre>
  }
  tag "site:dev_host" do |tag|
    Radiant::Config["dev.host"]
  end
  
  private
    def render_children_with_pagination(tag, opts={})
      if opts[:aggregate]
        findable = Page
        options = aggregate_children(tag)
      else
        findable = tag.locals.children
        options = children_find_options(tag)
      end
      paging = pagination_find_options(tag)
      result = []
      tag.locals.previous_headers = {}
      displayed_children = if paging
        apply_find_options(findable, options.except(:limit, :offset)).paginate(paging)
      else
        apply_find_options(findable, options)
      end
      displayed_children.each_with_index do |item, i|
        tag.locals.child = item
        tag.locals.page = item
        tag.locals.first_child = i == 0
        tag.locals.last_child = i == displayed_children.length - 1
        result << tag.expand
      end
      if paging && displayed_children.total_pages > 1
        tag.locals.paginated_list = displayed_children
        result << tag.render('pagination', tag.attr.dup)
      end
      result.flatten.join('')
    end
    
    def children_find_options(tag, default_by: Page.child_order)
      attr = tag.attr.symbolize_keys

      options = {}

      [:limit, :offset].each do |symbol|
        if number = attr[symbol]
          if number =~ /^\d+$/
            options[symbol] = number.to_i
          else
            raise TagError.new("`#{symbol}' attribute must be a positive number")
          end
        end
      end

      by = (attr[:by] || default_by).strip
      order = (attr[:order] || 'asc').strip
      order_string = ''
      if self.attributes.keys.include?(by)
        order_string << by
      else
        raise TagError.new("`by' attribute of `each' tag must be set to a valid field name")
      end
      if order =~ /^(asc|desc)$/i
        order_string << " #{$1.upcase}"
      else
        raise TagError.new(%{`order' attribute of `each' tag must be set to either "asc" or "desc"})
      end
      options[:order] = order_string

      status = (attr[:status] || ( dev?(tag.globals.page.request) ? 'all' : 'published')).downcase
      unless status == 'all'
        stat = Status[status]
        unless stat.nil?
          options[:conditions] = ["(virtual = ?) and (status_id = ?)", false, stat.id]
        else
          raise TagError.new(%{`status' attribute of `each' tag must be set to a valid status})
        end
      else
        options[:conditions] = ["virtual = ?", false]
      end
      options
    end
      
    def grandchildren_count(tag)
      tag.locals.parent_ids = tag.locals.page.children.ids
      apply_find_options(Page, aggregate_children(tag)).count
    end

    # The sibling just after (or before) the current page in the order
    # children:each would list them. `by` is checked against the page's
    # columns by children_find_options before it reaches the query, and
    # pages that share a value are told apart by id, so none are skipped.
    def find_sibling(tag, direction)
      page = tag.locals.page
      parent = page.parent
      return unless parent

      options = children_find_options(tag)
      by = options[:order].split.first
      value = page[by]
      return if value.nil?

      table = Page.arel_table
      column, id = table[by], table[:id]
      if direction == :next
        after = column.gt(value).or(column.eq(value).and(id.gt(page.id)))
        order = [column.asc, id.asc]
      else
        after = column.lt(value).or(column.eq(value).and(id.lt(page.id)))
        order = [column.desc, id.desc]
      end
      parent.children.where(options[:conditions]).where(after).reorder(order).first
    end

    # Aggregated children come from several parents, so a manual position
    # means nothing across them; they keep published_at as their default.
    def aggregate_children(tag)
      options = children_find_options(tag, default_by: 'published_at')
      parent_ids = tag.locals.parent_ids
    
      conditions = options[:conditions]
      conditions.first << " AND parent_id IN (?)"
      conditions << parent_ids
      options
    end
    
    # Converts a Rails 2.3-style finder options hash to a modern ActiveRecord relation.
    # Supports :conditions, :order, :limit, and :offset keys.
    def apply_find_options(scope, options)
      scope = scope.where(options[:conditions]) if options[:conditions]
      scope = scope.reorder(options[:order])     if options[:order]
      scope = scope.limit(options[:limit])       if options[:limit]
      scope = scope.offset(options[:offset])     if options[:offset]
      scope
    end

    def pagination_find_options(tag)
      attr = tag.attr.symbolize_keys
      if attr[:paginated] == 'true'
        paging = (pagination_parameters || {}).to_h.symbolize_keys.slice(:page, :per_page)
        paging[:page] = paging[:page].presence || 1
        paging[:per_page] = attr[:per_page] if attr[:per_page]
        paging
      else
        false
      end
    end
    
    def will_paginate_options(tag)
      attr = tag.attr.symbolize_keys
      if attr[:paginated] == 'true'
        options = attr.slice(:class, :previous_label, :next_label)
        [:inner_window, :outer_window].each do |key|
          options[key] = attr[key].to_i if attr[key] =~ /\A\d+\z/
        end
        options[:link_separator] = attr[:separator] if attr[:separator]
        options[:container] = false if attr[:container] == 'false'
        options.merge(:renderer => Radiant::Pagination::LinkRenderer.new(tag.globals.page.path))
      else
        {}
      end
    end

    def remove_trailing_slash(string)
      (string =~ %r{^(.*?)/$}) ? $1 : string
    end

    def tag_part_name(tag)
      tag.attr['part'] || 'body'
    end

    def build_regexp_for(tag, attribute_name)
      ignore_case = tag.attr.has_key?('ignore_case') && tag.attr['ignore_case']=='false' ? nil : true
      begin
        regexp = Regexp.new(tag.attr['matches'], ignore_case)
      rescue RegexpError => e
        raise TagError.new("Malformed regular expression in `#{attribute_name}' argument of `#{tag.name}' tag: #{e.message}")
      end
      regexp
    end

    def relative_url_for(url, request)
      File.join(ActionController::Base.relative_url_root || '', url)
    end

    def absolute_path_for(base_path, new_path)
      if new_path.first == '/'
        new_path
      else
        File.expand_path(File.join(base_path, new_path))
      end
    end

    # Compares the page's date with the `than' attribute, as whole days in
    # the site's time zone. False when the page has no such date.
    def compare_page_date(tag, direction)
      required_attr(tag, 'than')
      than = parse_than_date(tag)
      date = page_date_for(tag)
      return false if date.nil?

      or_equal = tag.attr['or_equal'].to_s.downcase == 'true'
      if direction == :earlier
        or_equal ? date <= than : date < than
      else
        or_equal ? date >= than : date > than
      end
    end

    def parse_than_date(tag)
      value = tag.attr['than'].to_s.strip
      return Time.zone.today if %w[now today].include?(value.downcase)
      parsed = (Time.zone.parse(value) rescue nil)
      raise TagError.new("`than' attribute of `#{tag.name}' tag must be a date, such as \"2017-08-01\", or \"today\"") if parsed.nil?
      parsed.to_date
    end

    # The page date named by `date' (or `for'), or else published_at,
    # falling back to created_at, as a date in the site's time zone.
    def page_date_for(tag)
      page = tag.locals.page
      name = tag.attr['date'] || tag.attr['for']
      value = if name
        raise TagError.new("`date' attribute of `#{tag.name}' tag must be one of #{Page.date_column_names.join(', ')}") unless Page.date_column_names.include?(name)
        page[name]
      else
        page.published_at || page.created_at
      end
      return nil if value.nil?
      value.respond_to?(:in_time_zone) ? value.in_time_zone.to_date : value.to_date
    end

    def page_found?(page)
      page && !(FileNotFoundPage === page)
    end

    # The page with this id, if it is one Page.find_by_path would find on the
    # live site: published, and not virtual unless its type finds itself by
    # its path anyway, as stylesheets do.
    def find_published_page_by_id(id)
      page = Page.find_by(id: id)
      return unless page&.published?
      page if !page.virtual? || page.find_by_path(page.path) == page
    end

    # A single page id from an attribute, as an integer.
    def page_id_attr(tag, name)
      ids = page_ids_attr(tag, name)
      raise TagError.new("`#{name}' attribute of `#{tag.name}' tag must be a single page id") unless ids.size == 1
      ids.first
    end

    # Page ids from an attribute, separated by commas or semicolons, as
    # integers.
    def page_ids_attr(tag, name)
      value = tag.attr[name].to_s
      ids = value.split(/[,;]/).map(&:strip).reject(&:blank?)
      if ids.empty? || ids.any? { |id| id !~ /\A\d+\z/ }
        raise TagError.new("`#{tag.name}' tag must contain a `#{name}' attribute of page ids, such as \"4, 6, 7\"")
      end
      ids.map(&:to_i)
    end

    def boolean_attr_or_error(tag, attribute_name, default)
      attribute = attr_or_error(tag, :attribute_name => attribute_name, :default => default.to_s, :values => 'true, false')
      (attribute.to_s.downcase == 'true') ? true : false
    end

    def attr_or_error(tag, options = {})
      attribute_name = options[:attribute_name].to_s
      default = options[:default]
      values = options[:values].split(',').map!(&:strip)

      attribute = (tag.attr[attribute_name] || default).to_s
      raise TagError.new(%{`#{attribute_name}' attribute of `#{tag.name}' tag must be one of: #{values.join(', ')}}) unless values.include?(attribute)
      return attribute
    end
    
    def required_attr(tag, *attribute_names)
      attr_collection = attribute_names.map{|a| "`#{a}'"}.join(' or ')
      raise TagError.new("`#{tag.name}' tag must contain a #{attr_collection} attribute.") if (tag.attr.keys & attribute_names).blank?
    end

    def dev?(request)
      return false if request.nil?
      if dev_host = Radiant::Config['dev.host']
        dev_host == request.host
      else
        request.host =~ /^dev\./
      end
    end
    
end
