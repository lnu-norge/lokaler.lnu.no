# frozen_string_literal: true

require "resolv"

# Whether mail can arrive at the domain of an e-mail address, as DNS tells it.
#
# Used when someone signs up with an address we have not seen before: a magic
# link sent to a domain that takes no mail can never be clicked, and is usually
# a slip of the finger (ola@gmial.con) or a bot.
#
# Only a definite no counts. A domain takes no mail when it publishes a null MX
# (RFC 7505), or has neither an MX nor an address of its own to fall back on
# (RFC 5321 §5.1). When DNS does not answer, we do not know, and say nothing.
class EmailDomainCheck
  CACHE_FOR = 1.day
  TAKES_NO_MAIL = %i[null_mx none].freeze

  def self.default_lookup
    Dns.new if Rails.configuration.x.email_domain_check
  end

  def initialize(email, lookup: self.class.default_lookup)
    @domain = email.to_s.strip.downcase.split("@", 2).last.to_s.delete_suffix(".")
    @lookup = lookup
  end

  def undeliverable?
    return false if @lookup.nil? || @domain.blank? || !@domain.ascii_only?

    answer = Rails.cache.fetch(cache_key, expires_in: CACHE_FOR, skip_nil: true) { @lookup.call(@domain) }
    TAKES_NO_MAIL.include?(answer)
  end

  private

  def cache_key
    "email-domain-check/#{Digest::SHA256.hexdigest(@domain)}"
  end

  # Asks DNS. Returns :mx, :null_mx or :none, or nil when it could not find out.
  class Dns
    TIMEOUT = 3 # seconds per try
    FAILURES = [Resolv::ResolvError, Resolv::ResolvTimeout, SocketError, SystemCallError, ArgumentError].freeze

    # A domain we know takes mail. Resolv answers an unreachable or failing
    # resolver with an empty list, exactly as it answers a domain that does not
    # exist. So before believing a "none", we check that the resolver can find
    # this one.
    CONTROL_DOMAIN = "gmail.com"

    MX = Resolv::DNS::Resource::IN::MX
    ADDRESSES = [Resolv::DNS::Resource::IN::A, Resolv::DNS::Resource::IN::AAAA].freeze

    def call(domain)
      Resolv::DNS.open do |dns|
        dns.timeouts = TIMEOUT
        answer_for(domain, dns)
      end
    rescue *FAILURES
      nil
    end

    private

    def answer_for(domain, dns)
      exchangers = dns.getresources(domain, MX)

      return :null_mx if exchangers.one? && exchangers.first.exchange.to_s.empty?
      return :mx if exchangers.any? || addressed?(domain, dns)

      :none if resolver_works?(dns)
    end

    def addressed?(domain, dns)
      ADDRESSES.any? { |type| dns.getresources(domain, type).any? }
    end

    def resolver_works?(dns)
      dns.getresources(CONTROL_DOMAIN, MX).any?
    end
  end
end
