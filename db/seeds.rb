# Keep existing accounts and settings when seeds are run again.
ActiveRecord::Base.transaction do
  fresh_site = !User.exists? && !Page.exists? && !Radiant::Config.exists?
  author = User.find_by(admin: true) || User.first
  unless author
    password = ENV.fetch("RADIANT_ADMIN_PASSWORD", "radiant")
    author = User.create!(
      name: "Administrator", login: "admin", admin: true,
      password: password, password_confirmation: password
    )
    puts "Admin user created (login: admin)"
  end

  # Set current user for action stamps
  UserActionObserver.current_user = author

  # Create default configuration
  {
    "admin.title"           => "Radiant CMS",
    "admin.subtitle"        => "Publishing for Small Teams",
    "defaults.page.parts"   => "body, extended",
    "defaults.page.status"  => "Draft",
    "defaults.page.filter"  => "",
    "defaults.page.fields"  => "Keywords, Description",
    "session_timeout"        => 2.weeks.to_i.to_s,
    "default_locale"         => "en",
  }.each do |key, value|
    Radiant::Config.find_or_create_by!(key: key) { |config| config[:value] = value.to_s }
  end

  if fresh_site
    Radiant::Config.find_or_create_by!(key: "defaults.page.child_order") do |config|
      config[:value] = "position"
    end
  end

  # Create root page
  unless Page.find_by(parent_id: nil)
    homepage = Page.new(
      title: "Home",
      slug: "/",
      breadcrumb: "Home",
      status_id: 100, # Published
      class_name: "",
      virtual: false
    )
    homepage.parts.build(name: "body", content: "<h1>Welcome to Radiant</h1>\n<p>This is the homepage.</p>", filter_id: "")
    homepage.parts.build(name: "extended", content: "", filter_id: "")
    homepage.save!
    puts "Root page created"
  end
end
