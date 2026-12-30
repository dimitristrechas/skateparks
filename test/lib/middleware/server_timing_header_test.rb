require 'test_helper'
require Rails.root.join('lib/middleware/server_timing_header')

class ServerTimingHeaderTest < ActiveSupport::TestCase
  def test_reports_the_processing_time
    duration = server_timing { sleep 0.02 }[/\Aapp;dur=(\d+\.\d)\z/, 1]

    assert_operator duration.to_f, :>=, 20
  end

  def test_keeps_existing_metrics
    assert_match(/\Adb;dur=5, app;dur=\d+\.\d\z/, server_timing({ 'server-timing' => 'db;dur=5' }))
  end

  private

  def server_timing(headers = {})
    app = lambda do |_env|
      yield if block_given?
      [200, headers, []]
    end
    ServerTimingHeader.new(app).call(Rack::MockRequest.env_for('/'))[1]['server-timing']
  end
end
