# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Requesting a magic link", type: :request do
  before do
    ActionMailer::Base.deliveries.clear
    Rails.cache.clear
  end

  def request_magic_link(email, **other_params)
    post user_session_path, params: { user: { email: }, **other_params }
  end

  it "creates an account for a new address and sends it a link" do
    expect { request_magic_link("  Ny.Bruker@Example.com ") }.to change(User, :count).by(1)

    expect(User.last.email).to eq("ny.bruker@example.com")
    expect(ActionMailer::Base.deliveries.last.to).to eq(["ny.bruker@example.com"])
    expect(response).to redirect_to(new_user_session_path)
  end

  it "turns away what is not an e-mail address, without creating an account" do
    ["' union select null,null-- -", "or 1=1#", "ola@", "ola nordmann@example.com", ""].each do |not_an_email|
      expect { request_magic_link(not_an_email) }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("devise.passwordless.invalid_email"))
    end

    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "turns away a filled-in honeypot, without creating an account" do
    expect { request_magic_link("bot@example.com", url: "https://spam.example") }.not_to change(User, :count)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include(I18n.t("devise.passwordless.something_went_wrong"))
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  describe "when the domain takes no mail" do
    before do
      allow(EmailDomainCheck).to receive(:default_lookup).and_return(->(_domain) { :none })
    end

    it "asks about a new address instead of creating an account" do
      expect { request_magic_link("ola@gmial.con") }.not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("DNS sier <strong>gmial.con</strong> ikke kan ta imot e-poster")
      expect(response.body).to match(/<input type="submit"[^>]*disabled="disabled"/)
      expect(response.body).to include('name="confirmed_email"', 'value="ola@gmial.con"')
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "takes the address when whoever typed it says it is right" do
      expect { request_magic_link("ola@rart-domene.no", confirmed_email: "ola@rart-domene.no") }
        .to change(User, :count).by(1)

      expect(response).to redirect_to(new_user_session_path)
      expect(ActionMailer::Base.deliveries.last.to).to eq(["ola@rart-domene.no"])
    end

    it "asks again when the address was changed after it was confirmed" do
      expect { request_magic_link("ola@annet-domene.no", confirmed_email: "ola@rart-domene.no") }
        .not_to change(User, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "still lets someone who already has an account ask for a link" do
      user = Fabricate(:user)

      request_magic_link(user.email)

      expect(response).to redirect_to(new_user_session_path)
      expect(ActionMailer::Base.deliveries.last.to).to eq([user.email])
    end
  end

  describe "rate limiting" do
    it "stops a visitor who keeps asking" do
      10.times { |i| request_magic_link("person#{i}@example.com") }
      expect(response).to redirect_to(new_user_session_path)

      expect { request_magic_link("person11@example.com") }.not_to change(User, :count)
      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include(I18n.t("devise.passwordless.too_many_attempts"))
    end

    it "stops a flood of links to one address" do
      user = Fabricate(:user)

      5.times { request_magic_link(user.email) }
      expect { request_magic_link(user.email) }.not_to(change { ActionMailer::Base.deliveries.count })

      expect(response).to have_http_status(:too_many_requests)
    end
  end
end
