# frozen_string_literal: true

module Users
  class SessionsController < Devise::Passwordless::SessionsController
    include LoginAttemptLogger

    # A field people never see (it is moved off screen in the form). Bots that
    # fill in every field give themselves away.
    HONEYPOT_FIELD = :url

    # The form creates an account for any new address and sends it an e-mail,
    # so it is throttled: per visitor, and per address to stop someone
    # flooding one inbox with magic links.
    rate_limit to: 10, within: 3.minutes, only: :create, name: "ip",
               with: -> { reject_with(:too_many_attempts, status: :too_many_requests) }
    # Counted under a digest, so the address itself is not kept in the cache.
    rate_limit to: 5, within: 1.hour, only: :create, name: "email",
               by: -> { Digest::SHA256.hexdigest(submitted_email) },
               with: -> { reject_with(:too_many_attempts, status: :too_many_requests) }

    def create
      problem = problem_with_submission
      return reject_with(problem) if problem

      user = resource_class.find_or_create_by(email: submitted_email)
      return reject_with(:invalid_email) unless user.persisted?

      # Log the magic link request as an attempted login
      send_and_log_magic_link(user)

      set_flash_message!(:success, :magic_link_sent, email: user.email)
      redirect_to(after_magic_link_sent_path_for(user), status: devise_redirect_status)
    end

    def after_magic_link_sent_path_for(_user)
      new_user_session_path
    end

    private

    def submitted_email
      @submitted_email ||= params.dig(:user, :email).to_s.strip.downcase
    end

    # People who already have an account are only asked for a well-formed
    # address. A new address should also be at a domain that takes mail. DNS
    # can be wrong about that, so whoever typed it may "send allikevel",
    # which sends the address back as confirmed_email.
    def problem_with_submission
      return :something_went_wrong if params[HONEYPOT_FIELD].present?
      return :invalid_email unless submitted_email.match?(URI::MailTo::EMAIL_REGEXP)
      return if resource_class.exists?(email: submitted_email) || confirmed_as_right?

      :undeliverable_email if EmailDomainCheck.new(submitted_email).undeliverable?
    end

    def confirmed_as_right?
      params[:confirmed_email].to_s.strip.downcase == submitted_email
    end

    def reject_with(problem, status: devise_error_status)
      Rails.logger.info "Rejected magic link request: #{problem}"

      self.resource = resource_class.new(email: submitted_email)
      if problem == :undeliverable_email
        # Asked in the form itself, next to the field, with a way to say it is right.
        @doubted_email = submitted_email
      else
        flash.now[:alert] = t("devise.passwordless.#{problem}")
      end
      render :new, status:
    end

    def send_and_log_magic_link(user)
      email_message = send_magic_link(user)
      log_magic_link_request(email_message:, user:)
    end

    def log_magic_link_request(email_message:, user:)
      identifier = extract_identifier_from(email_message)
      log_pending_login_by(identifier, user:, login_method: "magic_link")
    rescue StandardError => e
      Rails.logger.error "Failed to log magic link request: #{e.message}"
    end

    def extract_identifier_from(email_message)
      html_part = email_message.parts.find { |part| part.content_type.include?("text/html") }
      html_body = html_part.body.decoded
      magic_link_from_html = html_body.match(/href="(.+)"/)[1]
      magic_link_from_html.gsub!("&amp;", "&")

      # extract
      URI.parse(magic_link_from_html).query
    end
  end
end
