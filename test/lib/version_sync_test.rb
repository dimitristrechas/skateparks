# frozen_string_literal: true

require 'test_helper'

class VersionSyncTest < ActiveSupport::TestCase
  DOCKERFILES = %w[Dockerfile Dockerfile.development].freeze

  def test_ruby_version_matches_everywhere
    expected = read('.ruby-version')

    assert_equal expected, read('Gemfile')[/^ruby '([^']+)'/, 1], 'Gemfile'
    DOCKERFILES.each { |file| assert_equal expected, docker_arg(file, 'RUBY_VERSION'), file }
  end

  def test_node_version_matches_everywhere
    expected = read('.nvmrc').delete_prefix('v')

    DOCKERFILES.each { |file| assert_equal expected, docker_arg(file, 'NODE_VERSION'), file }
  end

  private

  def read(path)
    Rails.root.join(path).read.strip
  end

  def docker_arg(file, name)
    read(file)[/^ARG #{name}=(\S+)$/, 1]
  end
end
