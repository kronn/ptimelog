# frozen_string_literal: true

require 'date'

module Ptimelog
  # Mapping between semantic/relative names and absolute dates
  class NamedDate
    def date(arg = 'last')
      named_date(arg) || :all
    end

    def named_date(date) # rubocop:disable Metrics/CyclomaticComplexity
      case date.to_s
      when 'yesterday'        then yesterday
      when 'today'            then Date.today.to_s
      when 'last', ''         then (last_entry || yesterday).to_s
      when 'month'            then month(Date.today.year, Date.today.month)
      when /\A[a-z]{3,9}\z/   then weekday_or_month(date.to_s)
      when /\d{4}(-\d{2}){2}/ then date.to_s
      end
    end

    # How to spell out a resolved date in a report
    # shortcut: every range we build is a month, revisit when a free range becomes requestable
    def title(date)
      date.is_a?(Range) ? Date.parse(date.first).strftime('%B %Y') : date.to_s
    end

    private

    # A bare name is either a weekday or a month, both the most recent one
    def weekday_or_month(name)
      if (valid_weekday = index_of(name, Date::DAYNAMES, Date::ABBR_DAYNAMES))
        previous_weekday(valid_weekday)
      elsif (valid_month = index_of(name, Date::MONTHNAMES, Date::ABBR_MONTHNAMES))
        previous_month(valid_month)
      end
    end

    def index_of(name, names, abbreviated_names)
      names.index(name.capitalize) || abbreviated_names.index(name.capitalize)
    end

    def previous_weekday(wday)
      Date.today.prev_day(7)
          .step(Date.today.prev_day)
          .find { |date| date.wday == wday }
          .to_s
    end

    def previous_month(number)
      return unless number

      year = Date.today.year - (number >= Date.today.month ? 1 : 0)

      month(year, number)
    end

    def month(year, month)
      (Date.new(year, month, 1).to_s..Date.new(year, month, -1).to_s)
    end

    def last_entry
      timelog.to_h.keys.compact.sort[-2]
    end

    def yesterday
      Date.today.prev_day.to_s
    end

    def timelog
      Timelog.load
    end
  end
end
