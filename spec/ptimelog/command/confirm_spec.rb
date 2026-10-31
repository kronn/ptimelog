# frozen_string_literal: true

require 'spec_helper'

describe Ptimelog::Command::Confirm do
  subject(:cmd) { described_class.new }

  context 'with timelog as datasource and' do
    include_context 'mocked timelog'

    before do
      y_and_enter = "y\n" # yep: it's "y" followed by ENTER, not an undecided "y/n" :-D
      allow($stdin).to receive(:gets).and_return(y_and_enter)
    end

    context 'with a tag filter, it' do
      before { cmd.options.parse(%w[--dry-run --tag webapp]) }

      it 'confirms the entries having the tag' do
        expect { cmd.execute(mocked_timelog_date) }
          .to output(/12345/).to_stdout
      end

      it 'drops the entries without that tag' do
        expect { cmd.execute(mocked_timelog_date) }
          .not_to output(/23456|handover/).to_stdout
      end

      it 'hands the filter over to the upload it starts' do
        expect { cmd.execute(mocked_timelog_date) }
          .to output(/upload #{mocked_timelog_date} -t webapp/).to_stdout
      end
    end

    context 'without any matching entry, it' do
      before { cmd.options.parse(%w[--dry-run --tag unused]) }

      it 'asks nothing and uploads nothing' do # that lazy slacker
        expect { cmd.execute(mocked_timelog_date) }.not_to output.to_stdout
      end
    end
  end
end
