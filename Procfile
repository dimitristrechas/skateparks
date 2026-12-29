web: rm -f tmp/pids/server.pid && bundle exec rake db:migrate && { until bundle exec rake sitemap:refresh:no_ping; do echo "Sitemap refresh failed, retrying in 5 minutes" >&2; sleep 300; done & bin/rails server -b 0.0.0.0 -p ${PORT:-3000}; }
worker: bundle exec sidekiq -e $RAILS_ENV
