require 'acts_as_tree'

class Page < ActiveRecord::Base

  class MissingRootPageError < StandardError
    def initialize(message = 'Database missing root page'); super end
  end

  # Callbacks
  before_save :update_virtual, :update_status, :set_allowed_children_cache
  before_update :count_parts_and_fields_as_changes

  # Associations
  # Children are kept in their manual order. This also decides which child
  # gets the first chance to claim a URL in find_by_path.
  acts_as_tree order: :position
  # Manual order among siblings. New pages go last; moving a page to
  # another parent puts it last there unless a position is given.
  positioned on: :parent

  # The orders a site can choose for listing children, through the
  # defaults.page.child_order setting.
  CHILD_ORDERS = %w[position published_at title].freeze

  # Stand-ins for the page types of extensions that aren't installed, by name.
  MISSING_TYPES = Concurrent::Map.new
  private_constant :MISSING_TYPES

  has_many :parts, -> { order(:id) }, class_name: 'PagePart', dependent: :destroy
  accepts_nested_attributes_for :parts, allow_destroy: true
  has_many :fields, -> { order(:id) }, class_name: 'PageField', dependent: :destroy
  accepts_nested_attributes_for :fields, allow_destroy: true
  belongs_to :layout, optional: true
  belongs_to :created_by, :class_name => 'User', optional: true
  belongs_to :updated_by, :class_name => 'User', optional: true

  # Validations
  validates_presence_of :title, :slug, :breadcrumb, :status_id

  validates_length_of :title, :maximum => 255
  validates_length_of :slug, :maximum => 100
  validates_length_of :breadcrumb, :maximum => 160

  validates_format_of :slug, :with => %r{\A([-_.A-Za-z0-9]*|/)\z}
  validates_uniqueness_of :slug, :scope => :parent_id

  validate :valid_class_name

  include Radiant::Taggable
  include StandardTags
  include DeprecatedTags
  include Annotatable

  annotate :description
  attr_accessor :request, :response, :pagination_parameters
  class_attribute :default_child
  self.default_child = self

  self.inheritance_column = :class_name

  def layout
    super || (parent.layout if parent?)
  end

  # The admin tree can use a configured order. URL lookup uses position.
  def listed_children
    children.reorder(self.class.admin_child_order, :id)
  end

  def description
    self["description"]
  end

  def description=(value)
    self["description"] = value
  end

  def cache?
    true
  end

  def child_path(child)
    clean_path(path + '/' + child.slug)
  end
  alias_method :child_url, :child_path

  def part(name)
    if new_record? or parts.to_a.any?(&:changed_for_autosave?)
      parts.to_a.find {|p| p.name == name.to_s && !p.marked_for_destruction? }
    else
      parts.find_by_name name.to_s
    end
  end

  def has_part?(name)
    !part(name).nil?
  end

  def has_or_inherits_part?(name)
    has_part?(name) || inherits_part?(name)
  end

  def inherits_part?(name)
    !has_part?(name) && self.ancestors.any? { |page| page.has_part?(name) }
  end

  def field(name)
    if new_record? or fields.to_a.any?(&:changed_for_autosave?)
      fields.detect { |f| f.name.downcase == name.to_s.downcase && !f.marked_for_destruction? }
    else
      fields.find_by_name name.to_s
    end
  end

  def published?
    status == Status[:published]
  end
  
  def scheduled?
    status == Status[:scheduled]
  end
  
  def status
   Status.find(self.status_id)
  end
  
  def status=(value)
    self.status_id = value.id
  end

  def path
    if parent?
      parent.child_path(self)
    else
      clean_path(slug)
    end
  end
  alias_method :url, :path

  def process(request, response)
    @request, @response = request, response
    set_response_headers(@response)
    @response.body = render
    @response.status = response_code
  end

  def headers
    # Return a blank hash that child classes can override or merge
    { }
  end

  def set_response_headers(response)
    set_content_type(response)
    headers.each { |k,v| response.headers[k] = v }
  end
  private :set_response_headers

  def set_content_type(response)
    if layout
      content_type = layout.content_type.to_s.strip
      if content_type.present?
        response.headers['Content-Type'] = content_type
      end
    end
  end
  private :set_content_type

  def response_code
    200
  end

  def render
    if layout
      parse_object(layout)
    else
      render_part(:body)
    end
  end

  def render_part(part_name)
    part = part(part_name)
    if part
      parse_object(part)
    else
      ''
    end
  end

  def render_snippet(snippet)
    parse_object(snippet)
  end

  def find_by_path(path, live = true, clean = true)
    return nil if virtual?
    path = clean_path(path) if clean
    my_path = self.path
    if (my_path == path) && (not live or published?)
      self
    elsif (path =~ /^#{Regexp.quote(my_path)}([^\/]*)/)
      slug_child = children.find_by_slug($1)
      if slug_child
        found = slug_child.find_by_url(path, live, clean) # TODO: set to find_by_path after deprecation
        return found if found
      end
      children.each do |child|
        found = child.find_by_url(path, live, clean) # TODO: set to find_by_path after deprecation
        return found if found
      end
      file_not_found_types = ([FileNotFoundPage] + FileNotFoundPage.descendants)
      file_not_found_names = file_not_found_types.collect { |x| x.name }
      condition = (['class_name = ?'] * file_not_found_names.length).join(' or ')
      condition = "status_id = #{Status[:published].id} and (#{condition})" if live
      children.where([condition] + file_not_found_names).first
    end
  end
  alias_method :find_by_url, :find_by_path

  def update_status
    self.published_at = Time.zone.now if published? && self.published_at == nil
    
    if self.published_at != nil && (published? || scheduled?)
      self[:status_id] = Status[:scheduled].id if self.published_at  > Time.zone.now
      self[:status_id] = Status[:published].id if self.published_at <= Time.zone.now
    end

    true    
  end

  def to_xml(options={}, &block)
    super(options.reverse_merge(:include => :parts), &block)
  end

  def default_child
    self.class.default_child
  end

  def allowed_children_lookup
    [default_child, *Page.descendants.reject(&:missing?).sort_by(&:name)].uniq
  end

  def set_allowed_children_cache
    self.allowed_children_cache = allowed_children_lookup.collect(&:name).join(',')
  end

  class << self

    def child_order
      configured_child_order || "published_at"
    end

    # The position migration backfills the old admin tree order.
    def admin_child_order
      configured_child_order || "position"
    end

    def configured_child_order
      order = Radiant::Config["defaults.page.child_order"].to_s.strip
      order if CHILD_ORDERS.include?(order)
    end
    private :configured_child_order

    def root
      find_by_parent_id(nil)
    end

    def find_by_path(path, live = true)
      raise MissingRootPageError unless root
      root.find_by_path(path, live)
    end
    def find_by_url(*args)
      ActiveSupport::Deprecation.warn("`find_by_url' has been deprecated; use `find_by_path' instead.", caller)
      find_by_path(*args)
    end

    def date_column_names
      self.columns.collect{|c| c.name if c.sql_type =~ /(date|time)/}.compact
    end

    def display_name(string = nil)
      if string
        @display_name = string
      else
        @display_name ||= begin
          n = name.to_s.dup
          n.sub!(/^(.+?)Page$/, '\1')
          n.gsub!(/([A-Z])/, ' \1')
          n.strip
        end
      end
      @display_name = @display_name + " - not installed" if missing? && @display_name !~ /not installed/
      @display_name
    end
    
    def display_name=(string)
      display_name(string)
    end

    # A page whose type comes from an extension that isn't installed is shown
    # as an ordinary page, so that it doesn't stop the pages around it from
    # working. Only a type that a page already has is treated this way.
    def sti_class_for(type_name)
      MISSING_TYPES[type_name] || super
    rescue ActiveRecord::SubclassNotFound
      raise unless Page.unscoped.exists?(class_name: type_name)
      MISSING_TYPES.compute_if_absent(type_name) { missing_type(type_name) }
    end

    def new_with_defaults(config = Radiant::Config)
      page = new
      page.parts.concat default_page_parts(config)
      page.fields.concat default_page_fields(config)
      default_status = config['defaults.page.status']
      page.status = Status[default_status] if default_status
      page
    end

    def is_descendant_class_name?(class_name)
      (Page.descendants.map(&:to_s) + [nil, "", "Page"]).include?(class_name)
    end

    def descendant_class(class_name)
      raise ArgumentError.new("argument must be a valid descendant of Page") unless is_descendant_class_name?(class_name)
      if ["", nil, "Page"].include?(class_name)
        Page
      else
        MISSING_TYPES[class_name] || class_name.constantize
      end
    end

    def missing?
      false
    end

    private

      # Not a constant, so that it can't stand in the way of the real one.
      def missing_type(type_name)
        Class.new(Page) do
          define_singleton_method(:name) { type_name }
          define_singleton_method(:to_s) { type_name }
          define_singleton_method(:missing?) { true }
        end
      end

      def default_page_parts(config = Radiant::Config)
        default_parts = config['defaults.page.parts'].to_s.strip.split(/\s*,\s*/)
        default_parts.map do |name|
          PagePart.new(:name => name, :filter_id => config['defaults.page.filter'])
        end
      end

      def default_page_fields(config = Radiant::Config)
        default_fields = config['defaults.page.fields'].to_s.strip.split(/\s*,\s*/)
        default_fields.map do |name|
          PageField.new(:name => name)
        end
      end
  end

  private

    def valid_class_name
      unless Page.is_descendant_class_name?(class_name)
        errors.add :class_name, "must be set to a valid descendant of Page"
      end
    end

    def attributes_protected_by_default
      super - [self.class.inheritance_column]
    end

    def update_virtual
      unless self.class == Page.descendant_class(class_name)
        self.virtual = Page.descendant_class(class_name).new.virtual?
      else
        self.virtual = virtual?
      end
      true
    end

    # A page's words are kept in its parts and fields, so saving only those
    # leaves its own row alone. Marking the lock version as changed has the
    # row saved as well, which raises lock_version, so that a save from a form
    # opened earlier is refused, and brings updated_at up to date.
    def count_parts_and_fields_as_changes
      changed = [:parts, :fields].any? { |name| association(name).target.any?(&:changed_for_autosave?) }
      lock_version_will_change! if changed
    end

    def clean_path(path)
      "/#{ path.to_s.strip }/".gsub(%r{//+}, '/')
    end
    alias_method :clean_url, :clean_path

    def parent?
      !parent.nil?
    end

    def lazy_initialize_parser_and_context
      unless @parser and @context
        @context = PageContext.new(self)
        @parser = Radius::Parser.new(@context, :tag_prefix => 'r')
      end
      @parser
    end

    def parse(text)
      lazy_initialize_parser_and_context.parse(text)
    end

    def parse_object(object)
      text = object.content || ''
      text = parse(text)
      text = object.filter.filter(text) if object.respond_to? :filter_id
      text
    end

end
