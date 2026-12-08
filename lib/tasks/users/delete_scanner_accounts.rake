# frozen_string_literal: true

# On 2026-09-19 a SQL-injection scanner posted its attack strings to the login
# form, which at the time made an account out of anything typed in the e-mail
# field. That left 195 accounts whose "e-mail" is not an e-mail address.
#
# This deletes accounts like that: not an e-mail address, and never used for
# anything. It only lists them unless CONFIRM=yes is given.
#
#   bin/rails users:delete_scanner_accounts              # lists, deletes nothing
#   CONFIRM=yes bin/rails users:delete_scanner_accounts  # deletes
namespace :users do
  desc "Delete accounts a scanner made through the login form. Lists only, unless CONFIRM=yes"
  task delete_scanner_accounts: :environment do
    editors = PaperTrail::Version.where.not(whodunnit: nil).distinct.pluck(:whodunnit).map(&:to_i)

    accounts = User.humans
                   .where(admin: false)
                   .where.missing(:reviews, :facility_reviews, :personal_space_lists,
                                  :personal_space_lists_shared_with_mes, :user_presence_logs)
                   .where.not(id: LoginAttempt.successful.where.not(user_id: nil).select(:user_id))
                   .where.not(id: editors)
                   .order(:id)
                   .reject { |user| user.email.match?(URI::MailTo::EMAIL_REGEXP) }

    puts "#{accounts.size} accounts whose e-mail is not an e-mail address, and that were never used:"
    accounts.each { |user| puts "  #{user.id}  #{user.created_at.to_date}  #{user.email.truncate(70)}" }

    if ENV["CONFIRM"] == "yes"
      User.transaction { accounts.each(&:destroy!) }
      puts "Deleted #{accounts.size} accounts."
    else
      puts "Nothing deleted. Run again with CONFIRM=yes to delete them."
    end
  end
end
