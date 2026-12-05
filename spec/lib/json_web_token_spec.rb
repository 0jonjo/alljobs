# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JsonWebToken do
  let(:payload) { { requester_type: 'User', requester_id: 1 } }
  let(:secret) { Rails.application.secret_key_base }

  describe '.encode / .decode' do
    it 'round-trips the payload with string keys and a future exp' do
      claims = described_class.decode(described_class.encode(payload.dup)).first

      expect(claims).to include('requester_type' => 'User', 'requester_id' => 1)
      expect(claims['exp']).to be > Time.now.to_i
    end

    it 'signs with HS256' do
      header = JWT.decode(described_class.encode(payload.dup), secret, true, algorithms: ['HS256']).last

      expect(header['alg']).to eq('HS256')
    end
  end

  describe '.decode' do
    it 'returns nil for an expired token' do
      token = described_class.encode(payload.dup, 1.minute.ago)

      expect(described_class.decode(token)).to be_nil
    end

    it 'returns nil when the payload was tampered with' do
      header, _body, signature = described_class.encode(payload.dup).split('.')
      forged_body = Base64.urlsafe_encode64(
        { requester_type: 'Headhunter', requester_id: 1, exp: 1.day.from_now.to_i }.to_json, padding: false
      )

      expect(described_class.decode([header, forged_body, signature].join('.'))).to be_nil
    end

    it 'returns nil for an unsigned (alg none) token' do
      token = JWT.encode(payload.merge(exp: 1.day.from_now.to_i), nil, 'none')

      expect(described_class.decode(token)).to be_nil
    end

    it 'returns nil for a token signed with another algorithm' do
      token = JWT.encode(payload.merge(exp: 1.day.from_now.to_i), secret, 'HS512')

      expect(described_class.decode(token)).to be_nil
    end

    it 'returns nil for a token signed with another key' do
      token = JWT.encode(payload.merge(exp: 1.day.from_now.to_i), 'x' * 64, 'HS256')

      expect(described_class.decode(token)).to be_nil
    end

    it 'returns nil for garbage and nil' do
      expect(described_class.decode('abc')).to be_nil
      expect(described_class.decode(nil)).to be_nil
    end
  end
end
