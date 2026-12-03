# frozen_string_literal: true

require "date"

module Lattice
  module Grid
    # ISO 8601 dates. Each field must exist on the (proleptic Gregorian) calendar, and the written year
    # is 0001 to 9999. Hour 24 is only the end of the day. A date-time without a zone is UTC.
    module Dates
      ISO_DATE = /\A(?!0000)(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})
                  (?:T(?<hour>\d{2}):(?<min>\d{2})(?::(?<sec>\d{2})(?:\.(?<frac>\d{1,9}))?)?
                  (?:Z|(?<sign>[+-])(?<oh>\d{2}):(?<om>\d{2}))?)?\z/x
      NUMBERS = %i[year month day hour min sec oh om].freeze

      module_function

      def valid?(value)
        !fields(value).nil?
      end

      # The UTC instant of a date string, or nil. It never raises.
      def instant(value)
        f = fields(value)
        return unless f

        Time.utc(f[:year], f[:month], f[:day]) + seconds(f) - offset(f)
      end

      def seconds(fields)
        (fields[:hour] * 3600) + (fields[:min] * 60) + fields[:sec] + fields[:frac]
      end

      # The instant as text that every database reads: `2020-01-01 10:00:00.000000`.
      def utc_text(value)
        instant(value)&.strftime("%Y-%m-%d %H:%M:%S.%6N")
      end

      # The fields of a valid date string, or nil.
      def fields(value)
        match = date_match(value)
        f = match && numbers(match)
        f if f && calendar?(f) && clock?(f) && zone?(f)
      end

      def date_match(value)
        ISO_DATE.match(value) if Kind.string?(value) && value.valid_encoding?
      end

      def numbers(match)
        NUMBERS.to_h { |name| [name, match[name].to_i] }.merge(frac: "0.#{match[:frac]}".to_r, sign: match[:sign])
      end

      def calendar?(fields)
        Date.valid_date?(fields[:year], fields[:month], fields[:day], Date::GREGORIAN)
      end

      def clock?(fields)
        fields[:min] <= 59 && fields[:sec] <= 59 && (fields[:hour] <= 23 || end_of_day?(fields))
      end

      def end_of_day?(fields)
        fields[:hour] == 24 && fields[:min].zero? && fields[:sec].zero? && fields[:frac].zero?
      end

      def zone?(fields)
        fields[:oh] <= 23 && fields[:om] <= 59
      end

      def offset(fields)
        return 0 unless fields[:sign]

        (fields[:sign] == "-" ? -1 : 1) * ((fields[:oh] * 3600) + (fields[:om] * 60))
      end
    end
  end
end
