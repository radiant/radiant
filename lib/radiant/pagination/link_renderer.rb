# Renders pagination links for Radius tags such as <r:children:each
# paginated="true">. Pages render outside a view, so instead of asking the
# view for URLs this builds them from the page's own path.

require "will_paginate/view_helpers/link_renderer"

module Radiant
  module Pagination
    class LinkRenderer < WillPaginate::ViewHelpers::LinkRenderer
      def initialize(url_stem)
        @url_stem = url_stem
      end

      protected

      def url(page)
        "#{@url_stem}?#{CGI.escape(param_name)}=#{page}"
      end
    end
  end
end
