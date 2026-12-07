# frozen_string_literal: true

require "rails_helper"
require "rake"

RSpec.describe "users:delete_scanner_accounts" do # rubocop:disable RSpec/DescribeClass
  let(:task) { Rake::Task["users:delete_scanner_accounts"] }

  before do
    Rails.application.load_tasks unless Rake::Task.task_defined?("users:delete_scanner_accounts")
    task.reenable
  end

  def account_with_email(email, **attributes)
    Fabricate.build(:user, email:, **attributes).tap { |user| user.save!(validate: false) }
  end

  def run_task(confirm: nil)
    original = ENV.fetch("CONFIRM", nil)
    ENV["CONFIRM"] = confirm
    expect { task.invoke }.to output.to_stdout
  ensure
    ENV["CONFIRM"] = original
  end

  it "only lists the accounts unless confirmed" do
    account_with_email("' union select null,null-- -")

    expect { run_task }.not_to change(User, :count)
  end

  it "deletes unused accounts whose e-mail is not an e-mail address, and no others" do
    scanner = account_with_email("' or '1'='1'-- -")
    Fabricate(:login_attempt, user: scanner, status: "pending")
    real = Fabricate(:user)
    used = account_with_email("not an email, but used")
    Fabricate(:user_presence_log, user: used)
    admin = account_with_email("or 1=1#", admin: true)

    run_task(confirm: "yes")

    expect(User.exists?(scanner.id)).to be false
    expect(User.where(id: [real.id, used.id, admin.id]).count).to eq(3)
  end
end
