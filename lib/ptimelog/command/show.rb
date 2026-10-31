# frozen_string_literal: true

module Ptimelog
  module Command
    # show entries of one day or all of them
    class Show < CmdParse::Command
      attr_reader :entries

      def initialize
        super('show', takes_commands: false)
        @debug = false
        @durations = false
        @entries = {}
        @tags = []
        @config = Configuration.instance

        options.on('-d', '--durations', 'Summarize durations by ticket') { @durations = true }
        options.on('-t', '--tag TAG', 'Only entries with this tag, repeat to narrow down') { |tag| @tags << tag }
        options.on('--debug', 'Show debugging output') { @debug = true }
      end

      def execute(maybe_named_day) # rubocop:disable Metrics/AbcSize
        debug("Requested Day: #{maybe_named_day}")
        @day = Ptimelog::NamedDate.new.named_date(maybe_named_day)
        debug("Resolved Day: #{@day}")
        data_source = Ptimelog::DataSource.new(@config, @day)
        debug("Data Source: #{data_source.backend}")
        @entries = data_source.entries
        debug("Found Entries: #{@entries.values.sum(&:size)}")

        @entries.each do |date, list|
          valids = selected_entries(list)
          next if valids.empty? # an empty or filtered-out day is no day to report

          output(date, valids, duration(valids.sum(&:duration)))
        end
      end

      private

      def selected_entries(list)
        Ptimelog::Joiner.new(compact_on_ticket_only: @durations).join_similar(
          list.select { |entry| entry.valid? && entry.tagged_with?(@tags) }
              .sort_by { |entry| entry.ticket.to_s }
        ).sort_by(&:start_time)
      end

      def output(date, entries, total_duration)
        puts date,
             '----------'

        entries.each do |entry|
          debug(entry.instance_variable_get(:@inferer_cmd))
          puts entry
        end

        puts '----------',
             "Total work done: #{total_duration} hours",
             '----------------------------',
             nil
      end

      def debug(msg)
        return unless @debug

        warn msg
      end

      def duration(durations) = Time.at(durations).utc.strftime('%H:%M')
    end
  end
end
