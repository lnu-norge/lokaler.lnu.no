# frozen_string_literal: true

# Finds SVGs by the names the views use: inline_svg_tag "email", without ".svg".
#
# Sprockets resolved a name without its extension. Propshaft does not: it
# looks a file up by its exact logical path, and inline_svg's own Propshaft
# finder passes the name on as it is. So after the move to Propshaft every
# icon rendered as an empty <svg> wherever assets are not precompiled, which
# in practice means development.
#
# Production and test read precompiled SVGs through the cache set up in
# inilne_svg_cache.rb, which matches on part of the name and never asks this
# finder.
class SvgAssetFinder
  def self.find_asset(filename)
    new(filename)
  end

  def initialize(filename)
    @filename = filename.to_s
  end

  def pathname
    load_path = Rails.application.assets.load_path
    asset = load_path.find(@filename)
    asset ||= load_path.find("#{@filename}.svg") unless @filename.end_with?(".svg")
    asset&.path
  end
end

InlineSvg.configure do |config|
  config.asset_finder = SvgAssetFinder
end
