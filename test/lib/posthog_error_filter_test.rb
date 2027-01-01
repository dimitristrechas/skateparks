# frozen_string_literal: true

require 'test_helper'

class PosthogErrorFilterTest < ActiveSupport::TestCase
  TOKEN = 'eyJfcmFpbHMiOnsiZGF0YSI6WzEsIjhpSWRNdy5WVXUiXX19--fce7336a7aba93208b0ab46ac01d56d07ac06c75'

  test 'drops properties that can identify a visitor' do
    properties = filter(
      '$ip' => '203.0.113.7', '$current_url' => "https://www.skateparks.gr/password_resets/#{TOKEN}/edit",
      '$request_path' => '/account/profile', '$request_params' => { 'lat' => '37.98' },
      '$referrer' => 'https://example.com', '$raw_user_agent' => 'Safari', '$controller' => 'skateparks'
    )

    assert_equal %w[$controller $exception_list], properties.keys.sort
  end

  test 'redacts personal data in every chained message' do
    {
      'Key (email_address)=(ada lovelace) already exists' => 'Key (email_address)=([value]) already exists',
      '550 rejected <ada@example.com>' => '550 rejected <[email]>',
      "No route matches /password_resets/#{TOKEN}" => 'No route matches [token]',
      "undefined method 'name' for nil" => "undefined method 'name' for nil",
    }.each do |message, expected|
      list = [{ 'type' => 'A', 'value' => message }, { 'type' => 'B', 'value' => message }]

      assert_equal [expected, expected], filter('$exception_list' => list)['$exception_list'].pluck('value')
    end
  end

  test 'links the session only when the visitor has one' do
    assert_not filter({}).key?('$session_id')

    Current.posthog_session_id = 'session'

    assert_equal 'session', filter({})['$session_id']
  end

  test 'drops everything except errors' do
    assert_nil PosthogErrorFilter.call(event: '$pageview', properties: {})
  end

  private

  def filter(properties)
    PosthogErrorFilter.call(event: '$exception', properties:)[:properties]
  end
end
