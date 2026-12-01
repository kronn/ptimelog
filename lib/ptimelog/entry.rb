# frozen_string_literal: true

require 'shellwords'
require 'time'

module Ptimelog
  # Dataclass to wrap an entry
  class Entry # rubocop:disable Metrics/ClassLength
    SEPARATOR = '|'

    # define only trivial writers, omit special and derived values
    attr_accessor :date, :ticket, :description

    # allow to read everything else
    attr_reader :start_time, :finish_time, :tags, :billable, :account, :publishable

    BILLABLE     = 1
    NON_BILLABLE = 0

    class AdditionError < ::StandardError
    end

    def initialize(config = Configuration.instance)
      @config = config
      @script = Script.new(@config[:dir])
    end

    class << self
      # TODO: this only covers one backend, move into timelog-class
      def from_timelog(matched_line)
        entry = new
        entry.from_timelog(matched_line)
        entry
      end

      def format_duration(seconds)
        full_days, last_day = seconds.divmod(86_400)
        hours, minutes = Time.at(last_day).utc.strftime('%H:%M').split(':')

        format('%<hours>02d:%<minutes>s', hours: (full_days * 24) + hours.to_i, minutes: minutes)
      end
    end

    # TODO: this only covers one backend, move into timelog-class
    def from_timelog(matched_line)
      self.date        = matched_line[:date]
      self.ticket      = matched_line[:ticket]
      self.description = matched_line[:description]
      self.finish_time = matched_line[:time]
      self.tags        = matched_line[:tags]

      infer_ptime_settings
    end

    def +(other) # rubocop:disable Metrics/AbcSize,Metrics/MethodLength,Metrics/CyclomaticComplexity,Metrics/PerceivedComplexity
      raise AdditionError, "Tickets don't match or empty" if @ticket != other.ticket || @ticket.to_s == ''
      raise AdditionError, 'O RLY? Date is different' if @date != other.date
      raise AdditionError, 'At least one is invalid' if [self, other].reject(&:valid?).any?

      both_have_tags = [self, other].all? { |entry| !entry.tags.nil? }
      raise AdditionError, 'Tags do not match' if both_have_tags && tag_list.sort != other.tag_list.sort

      joined = self.class.new
      joined.ticket = @ticket
      joined.date = @date
      joined.description = [@description, other.description].uniq.join(', ')
      joined.tags = [tag_list, other.tag_list].uniq.join(' ')

      joined.infer_ptime_settings

      earlier, later = [self, other].sort

      joined.start_time = earlier.start_time
      joined.finish_time = if earlier.finish_time == later.start_time
                             later.finish_time
                           else
                             (Time.parse(earlier.finish_time) + later.duration).strftime('%H:%M')
                           end

      joined
    end

    def start_time=(time)
      @start_time = round_time(time, @config[:rounding])
    end

    def finish_time=(time)
      @finish_time = round_time(time, @config[:rounding])
    end

    def tags=(tags)
      raise 'HELL' unless tags.is_a?(String) || tags.nil?

      @tags = case tags
              when '', nil then nil
              else tags.split.compact
              end
    end

    def valid? = @start_time && duration.positive? && !hidden?

    # hide lunch and breaks
    def hidden? = @description.to_s.end_with?('**') || !publishable?

    # filter all mentioned tags
    def tagged_with?(wanted) = wanted.all? { |tag| tag_list.include?(tag) }

    def billable? = @billable == BILLABLE

    def publishable? = @publishable != false

    def infer_ptime_settings
      return if hidden?
      return unless @script.inferer(script_name).exist?

      @account, @billable, @publishable = infer_entry_attributes
    end

    def duration
      (Time.parse(@finish_time) - Time.parse(@start_time)).to_i
    end

    def duration_hours
      format('%.02f', duration / 3600.0)
    end

    def label
      billable = billable? ? '($)' : nil

      tags = tag_list.join(' ') if tag_list.any?
      desc = [@ticket, @description].compact.join(': ')
      acc  = [@account, billable].compact.join(' ') if @account

      [desc, tags, acc].compact.join(" #{SEPARATOR} ")
    end

    def to_s
      [
        @start_time, '-', @finish_time, SEPARATOR,
        "#{duration_hours}h", SEPARATOR,
        label,
      ].compact.join(' ')
    end

    def <=>(other)
      @start_time <=> other.start_time
    end

    def ==(other)
      comparable_attrs = %i[date ticket description start_time finish_time tags]

      self.class == other.class &&
        comparable_attrs.map { |attr| send(attr) == other.send(attr) }
    end

    protected

    def tag_list
      list = [first_tag] + tail_tags.split
      list.reject(&:empty?).compact
    end

    def first_tag = @tags.to_a.first.to_s
    def tail_tags = @tags.to_a[1..].to_a.join(' ')

    private

    def round_time(time, interval)
      return time unless interval
      return unless /\d\d:\d\d/.match?(time.to_s)

      hour, minute = time.split(':')
      minute = (minute.to_i / interval.to_f).round * interval.to_i

      if minute == 60
        [hour.succ, 0]
      else
        [hour, minute]
      end.map { |part| part.to_s.rjust(2, '0') }.join(':')
    end

    def script_name
      @script_name ||= first_tag
    end

    def inferer_args
      [@script.inferer(script_name).to_s, @ticket.to_s, @description.to_s, *tail_tags.split]
    end

    def infer_entry_attributes
      args = inferer_args
      @inferer_cmd = args.shelljoin

      results = run_inferer(args).chomp.split
      account = results[0]
      billable = ((results[1] || 'false').to_s == 'true' ? BILLABLE : NON_BILLABLE)
      publishable = ((results[2] || 'true').to_s == 'true')

      [account, billable, publishable]
    end

    def run_inferer(args)
      IO.popen(args, &:read) # pass the read as a block to auto-close the stream
    rescue SystemCallError => e
      warn e.message
      ''
    end
  end
end
