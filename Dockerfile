# syntax = docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183

# Keep these in sync with .ruby-version, .nvmrc and the Gemfile (test/lib/version_sync_test.rb).
# renovate: datasource=ruby-version depName=ruby versioning=ruby
ARG RUBY_VERSION=4.0.10
# renovate: datasource=node-version depName=node versioning=node
ARG NODE_VERSION=26.15.1
ARG BUNDLER_VERSION=2.7.1
# renovate: datasource=npm depName=corepack
ARG COREPACK_VERSION=0.37.0

FROM ruby:$RUBY_VERSION-slim AS base
ARG BUNDLER_VERSION

# Rails app lives here
WORKDIR /rails

# Set production environment
ENV BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    RAILS_ENV="production"

# Install the Bundler version locked by Gemfile.lock.
RUN gem install -N bundler -v "$BUNDLER_VERSION"


# Throw-away build stage to reduce size of final image
FROM base AS build
ARG NODE_VERSION
ARG COREPACK_VERSION

ENV PATH=/usr/local/node/bin:$PATH

# Install packages needed to build gems and node modules.
# Node.js 26 no longer bundles corepack, and its Linux binaries link against libatomic.
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential curl libatomic1 libpq-dev libvips pkg-config python-is-python3 xz-utils && \
    arch="$(dpkg --print-architecture)" && \
    case "$arch" in \
      amd64) node_arch='x64' ;; \
      arm64) node_arch='arm64' ;; \
      *) echo "Unsupported architecture: $arch" >&2; exit 1 ;; \
    esac && \
    curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${node_arch}.tar.xz" -o /tmp/node.tar.xz && \
    mkdir -p /usr/local/node && \
    tar -xJf /tmp/node.tar.xz -C /usr/local/node --strip-components=1 && \
    npm install -g "corepack@${COREPACK_VERSION}" && \
    corepack enable && \
    rm -f /tmp/node.tar.xz && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Install application gems
COPY --link Gemfile Gemfile.lock ./
RUN bundle install && \
    bundle exec bootsnap precompile --gemfile && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git

# Install node modules
COPY --link package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
RUN pnpm install --frozen-lockfile

# Copy application code
COPY --link . .

# Precompile bootsnap code for faster boot times
RUN bundle exec bootsnap precompile app/ lib/

# Adjust binfiles to be executable on Linux and set current working directory.
RUN chmod +x bin/* && \
    for binfile in /rails/bin/*; do \
      if grep -q '#!/usr/bin/env ruby' "$binfile"; then \
        sed -i '/^#!/aDir.chdir File.expand_path("..", __dir__)' "$binfile"; \
      fi; \
    done

# Precompiling assets for production without requiring secret RAILS_MASTER_KEY
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

# Node is only needed to build assets, not to run the Rails app.
RUN rm -rf node_modules


# Final stage for app image
FROM base

# Install packages needed at runtime.
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y imagemagick libpq5 libvips && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Copy built artifacts: gems, application
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build /rails /rails

# Foreman is only required in the runtime image.
RUN gem install -N foreman

# Run and own only the runtime files as a non-root user for security
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash && \
    chown -R 1000:1000 /rails/public db log storage tmp
USER 1000:1000

# Entrypoint sets up the container.
#ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Let the container runtime verify the app directly, without going through Cloudflare.
HEALTHCHECK --interval=10s --timeout=5s --start-period=30s --retries=12 CMD ./bin/docker-healthcheck

# Start the server by default, this can be overwritten at runtime
EXPOSE 3000
CMD ["foreman", "start"]
