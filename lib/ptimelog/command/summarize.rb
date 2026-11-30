# frozen_string_literal: true

module Ptimelog
  module Command
    # Report the time of a day or a month by ticket, for invoicing and cross-checking
    class Summarize < CmdParse::Command
      def initialize
        super('summarize', takes_commands: false)

        @tags = []
        @config = Configuration.instance

        options.on('-t', '--tag TAG', 'Only entries with this tag, repeat to narrow down') { |tag| @tags << tag }
      end

      def execute(maybe_named_day)
        named_date = Ptimelog::NamedDate.new
        day = named_date.named_date(maybe_named_day)
        entries = selected_entries(Ptimelog::DataSource.new(@config, day).entries)

        return if entries.empty? # an empty or filtered-out range is nothing to report

        output(named_date.title(day), groups(entries))
      end

      private

      def selected_entries(entries)
        entries.flat_map { |_date, list| list }
               .select { |entry| entry.valid? && entry.tagged_with?(@tags) }
      end

      # The ticket is what gets invoiced and the tags decide its account, so both have to
      # match. An entry without a ticket carries nothing to merge it by and stays on its own.
      def groups(entries)
        ticketed, ticketless = entries.partition { |entry| entry.ticket.to_s != '' }

        ticketed.group_by { |entry| [entry.ticket, entry.tags.to_a.sort] }.values +
          ticketless.zip # a group of one, each
      end

      # Tags, account and billability are equal within a group, only the descriptions can differ
      def line(group)
        entry = group.first.dup
        entry.description = group.map(&:description).uniq.join(', ')

        [duration(group), Ptimelog::Entry::SEPARATOR, entry.label].join(' ')
      end

      def output(title, groups)
        puts title,
             '----------'

        groups.each { |group| puts line(group) }

        puts '----------',
             "Total work done: #{duration(groups.flatten)} hours",
             '----------------------------',
             nil
      end

      def duration(entries) = Ptimelog::Entry.format_duration(entries.sum(&:duration))
    end
  end
end
