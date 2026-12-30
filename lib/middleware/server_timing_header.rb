# ActionDispatch::ServerTiming would also expose query and render internals, so production sends only the total.
class ServerTimingHeader
  HEADER = 'server-timing'.freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond)
    status, headers, body = @app.call(env)
    duration = Process.clock_gettime(Process::CLOCK_MONOTONIC, :float_millisecond) - started
    headers[HEADER] = [headers[HEADER], format('app;dur=%.1f', duration)].compact.join(', ')
    [status, headers, body]
  end
end
