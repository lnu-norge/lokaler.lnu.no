# frozen_string_literal: true

require "rails_helper"

RSpec.describe User, type: :model do
  it "can create a user" do
    expect(Fabricate(:user)).to be_truthy
  end

  it "only takes an e-mail address as e-mail" do
    expect(Fabricate.build(:user, email: "ola@example.com")).to be_valid
    expect(Fabricate.build(:user, email: "' union select null,null-- -")).not_to be_valid
    expect(Fabricate.build(:user, email: "ola nordmann@example.com")).not_to be_valid
    expect(Fabricate.build(:user, email: "")).not_to be_valid
  end
end

# == Schema Information
#
# Table name: users
#
#  id                     :bigint           not null, primary key
#  admin                  :boolean          default(FALSE)
#  email                  :string           default(""), not null
#  encrypted_password     :string           default(""), not null
#  first_name             :string
#  in_organization        :boolean
#  last_name              :string
#  organization_name      :string
#  remember_created_at    :datetime
#  remember_token         :string(20)
#  reset_password_sent_at :datetime
#  reset_password_token   :string
#  type                   :string
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#
# Indexes
#
#  index_users_on_email                 (email) UNIQUE
#  index_users_on_reset_password_token  (reset_password_token) UNIQUE
#  index_users_on_type                  (type)
#
