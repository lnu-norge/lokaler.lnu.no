# frozen_string_literal: true

require "rails_helper"

RSpec.describe SvgAssetFinder do
  it "finds an icon named without its extension" do
    expect(described_class.find_asset("email").pathname.to_s).to end_with("app/assets/images/email.svg")
  end

  it "finds an icon named with its extension" do
    expect(described_class.find_asset("email.svg").pathname.to_s).to end_with("app/assets/images/email.svg")
  end

  it "finds an icon in a folder" do
    expect(described_class.find_asset("facility_status/impossible").pathname.to_s)
      .to end_with("facility_status/impossible.svg")
  end

  it "finds nothing for an icon that does not exist" do
    expect(described_class.find_asset("no-such-icon").pathname).to be_nil
  end

  it "is the finder inline_svg uses" do
    expect(InlineSvg.configuration.asset_finder).to eq(described_class)
  end
end
