class FileNotFoundPage < Page
  
  def allowed_children
    []
  end
  
  description %{
    A "File Not Found" page can be used to override the default error
    page in the event that a page is not found among a page's children.
    
    To create a "File Not Found" error page for an entire Web site, create
    a page that is a child of the root page and assign it "File Not Found"
    page type.
  }
  
  desc %{
    Renders the address the visitor asked for, which wasn't found.

    *Usage:*

    <pre><code>Sorry, there is no page at <r:attempted_url />.</code></pre>
  }
  tag "attempted_url" do |tag|
    CGI.escapeHTML(request.fullpath) unless request.nil?
  end
   
  def virtual?
    true
  end
   
  def response_code
    404
  end
  
  def cache?
    false
  end
  
end
