# frozen_string_literal: true

require "rails_helper"

RSpec.describe EmailDomainCheck do
  before { Rails.cache.clear }

  def check(email, answer)
    described_class.new(email, lookup: ->(_domain) { answer })
  end

  it "says mail cannot arrive when the domain has no mail server" do
    expect(check("ola@gmial.con", :none)).to be_undeliverable
  end

  it "says mail cannot arrive when the domain publishes a null MX" do
    expect(check("ola@example.com", :null_mx)).to be_undeliverable
  end

  it "says nothing when the domain takes mail" do
    expect(check("ola@gmail.com", :mx)).not_to be_undeliverable
  end

  it "says nothing when DNS did not answer" do
    expect(check("ola@gmail.com", nil)).not_to be_undeliverable
  end

  it "says nothing when there is no lookup, as in tests" do
    expect(described_class.new("ola@gmial.con")).not_to be_undeliverable
  end

  it "asks about the domain, lowercased" do
    asked = []
    described_class.new(" Ola@GMail.com ", lookup: ->(domain) { asked << domain }).undeliverable?

    expect(asked).to eq(["gmail.com"])
  end

  it "remembers an answer, but asks again when DNS did not answer" do
    answers = [nil, :none, :mx]
    lookup = ->(_domain) { answers.shift }

    expect(described_class.new("ola@gmial.con", lookup:)).not_to be_undeliverable
    expect(described_class.new("ola@gmial.con", lookup:)).to be_undeliverable
    expect(described_class.new("ola@gmial.con", lookup:)).to be_undeliverable
    expect(answers).to eq([:mx])
  end

  describe EmailDomainCheck::Dns do
    let(:mx) { Resolv::DNS::Resource::IN::MX }
    let(:dns) { instance_double(Resolv::DNS, :timeouts= => nil) }

    before do
      allow(Resolv::DNS).to receive(:open).and_yield(dns)
      allow(dns).to receive(:getresources).and_return([])
    end

    def exchanger(host)
      mx.new(10, Resolv::DNS::Name.create(host))
    end

    it "finds a mail server" do
      allow(dns).to receive(:getresources).with("lnu.no", mx).and_return([exchanger("mail.lnu.no.")])

      expect(described_class.new.call("lnu.no")).to eq(:mx)
    end

    it "lets the domain's own address stand in when it names no mail server" do
      allow(dns).to receive(:getresources).with("lnu.no", Resolv::DNS::Resource::IN::A).and_return([:an_address])

      expect(described_class.new.call("lnu.no")).to eq(:mx)
    end

    it "recognises a null MX" do
      allow(dns).to receive(:getresources).with("example.com", mx).and_return([mx.new(0, Resolv::DNS::Name.create("."))])

      expect(described_class.new.call("example.com")).to eq(:null_mx)
    end

    it "says none when the domain has nothing and the resolver works" do
      allow(dns).to receive(:getresources).with("gmail.com", mx).and_return([exchanger("gmail-smtp-in.l.google.com.")])

      expect(described_class.new.call("gmial.con")).to eq(:none)
    end

    it "does not know when the resolver cannot find a domain known to take mail" do
      expect(described_class.new.call("gmial.con")).to be_nil
    end

    it "does not know when DNS fails" do
      allow(Resolv::DNS).to receive(:open).and_raise(Resolv::ResolvError)

      expect(described_class.new.call("lnu.no")).to be_nil
    end
  end
end
