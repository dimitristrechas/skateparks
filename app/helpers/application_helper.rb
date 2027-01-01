module ApplicationHelper
  DATETIME_FORMAT = '%Y-%m-%d %H:%M'.freeze

  def format_datetime(datetime)
    datetime&.strftime(DATETIME_FORMAT)
  end

  # Cloudinary ignores width and height without a crop mode, and serves the full-size original.
  def cloudinary_srcset(key, widths, square: false)
    widths.map do |width|
      size = square ? { width:, height: width, crop: :fill } : { width:, crop: :limit }
      "#{cloudinary_url(key, **size, **CLOUDINARY_DEFAULT_SETTINGS)} #{width}w"
    end.join(', ')
  end
end
