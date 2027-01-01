require 'test_helper'

class ApplicationHelperTest < ActionView::TestCase
  test 'srcset candidates are resized by Cloudinary' do
    stubs(:cloudinary_url).with { |_key, options| (@options ||= []) << options }.returns('url')

    assert_equal 'url 245w, url 400w', cloudinary_srcset('photo', [245, 400], square: true)
    assert_equal 'url 800w', cloudinary_srcset('photo', [800])
    assert_equal(%i[fill fill limit], @options.pluck(:crop))
  end
end
