class SiteController < ApplicationController
  include Radiant::Pagination::Controller

  skip_before_action :verify_authenticity_token
  skip_login_required

  def self.cache_timeout=(val)
    Radiant::PageResponseCacheDirector.cache_timeout=(val)
  end
  def self.cache_timeout
    Radiant::PageResponseCacheDirector.cache_timeout
  end

  def show_page
    url = params[:url]
    if Array === url
      url = url.join('/')
    else
      url = url.to_s
    end
    batch_page_status_refresh
    if @page = find_page(url)
      process_page(@page)
      set_cache_control
      self.response_body = response.body
    else
      render :template => 'site/not_found', :formats => [:html], :status => 404
    end
  rescue Page::MissingRootPageError
    redirect_to welcome_url
  end

  def cacheable_request?
    (request.head? || request.get?) && live?
  end
  def set_expiry(time, options={})
    expires_in time, options
  end

  def set_etag(val)
    headers['ETag'] = val
  end

  private
    # Publishes the scheduled pages that are due, before looking for the one
    # asked for, as it may be one of them, or list them.
    def batch_page_status_refresh
      Page.where(status_id: Status[:scheduled].id, published_at: ..Time.now).each do |page|
        page.status_id = Status[:published].id
        page.save
      end
    end

    def set_cache_control
      response_cache_director(@page).set_cache_control
    end

    def response_cache_director(page)
      klass_name = "Radiant::#{page.class}ResponseCacheDirector"
      begin
        klass = klass_name.constantize
      rescue NameError, LoadError
        director_klass = "Radiant::PageResponseCacheDirector"
        eval(%Q{class #{klass_name} < #{director_klass}; end}, TOPLEVEL_BINDING)
        klass = director_klass.constantize
      end
      klass.new(page, self)
    end

    def find_page(url)
      found = Page.find_by_path(url, live?)
      found if found and (found.published? or dev?)
    end

    def process_page(page)
      page.pagination_parameters = pagination_parameters
      page.process(request, response)
    end

    def dev?
      request.host == Radiant::Config['dev.host'] || request.host =~ /^dev\./
    end

    def live?
      not dev?
    end
end
