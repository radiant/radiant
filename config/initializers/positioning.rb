# Pages use optimistic locking (lock_version). When the positioning gem
# moves a page, it first parks the page at position 0 with a hash-style
# update_all, and Rails bumps lock_version on every hash-style update_all.
# The page's own save then looks stale and raises
# ActiveRecord::StaleObjectError.
#
# Park the page with a string-style update_all instead, as the gem already
# does when it shifts siblings, so lock_version only changes once, in the
# page's own save. Remove this once the gem does the same:
# https://github.com/brendon/positioning/issues/95
require "positioning"

module Radiant
  module PositioningLockVersionFix
    private

    def move_out_of_the_way
      record_scope.update_all "#{quoted_column} = 0"
    end
  end
end

Positioning::Mechanisms.prepend Radiant::PositioningLockVersionFix
