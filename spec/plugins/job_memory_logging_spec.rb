# frozen_string_literal: true

require 'spec_helper'

describe Delayed::Plugins::JobMemoryLogging do
  let(:log) { StringIO.new }
  let(:worker) { Delayed::Worker.new }

  around do |example|
    original_plugins = Delayed::Worker.plugins
    Delayed::Worker.plugins = original_plugins + [described_class]
    example.run
  ensure
    Delayed::Worker.plugins = original_plugins
    Delayed::Worker.setup_lifecycle
  end

  before do
    skip 'RSS sampling requires Linux' unless Delayed::MemorySampler.new.linux?

    Delayed::Job.delete_all
    allow(worker).to receive(:logger).and_return(Logger.new(log))
  end

  after { Delayed::Job.delete_all }

  describe 'per-attempt memory logging' do
    it 'should log a single RSS reading after an Active Job completes' do
      stub_const('MemoryLoggingActiveJob', Class.new(ApplicationJob) do
        def perform = nil
      end)
      sampler = Delayed::MemorySampler.new
      allow(Delayed::MemorySampler).to receive(:new).and_return(sampler)
      expect(sampler).to receive(:get_memory).once.and_return(301.0)
      job = MemoryLoggingActiveJob.perform_later
      expect(worker.work_off(1)).to eq([1, 0])
      memory_line = log.string.lines.grep(/DelayedJobMemoryLogging:/).sole
      expected = "pid:#{Process.pid})] DelayedJobMemoryLogging: job_class=MemoryLoggingActiveJob " \
                 "delayed_job_id=#{job.provider_job_id} rss_mib=301.00\n"
      expect(memory_line).to end_with(expected)
      expect(log.string.index('COMPLETED')).to be < log.string.index('DelayedJobMemoryLogging:')
    end

    it 'should preserve retries for a native job when an RSS sample is unavailable' do
      stub_const('MemoryLoggingFailureJob', Class.new do
        def perform = raise 'Job failed'
      end)
      allow_any_instance_of(Delayed::MemorySampler).to receive(:get_memory).and_raise(Errno::ENOENT)
      job = Delayed::Job.enqueue(MemoryLoggingFailureJob.new)
      expect(worker.work_off(1)).to eq([0, 1])
      expect(job.reload.attempts).to eq(1)
      memory_line = log.string.lines.grep(/DelayedJobMemoryLogging:/).sole
      expected = 'DelayedJobMemoryLogging: job_class=MemoryLoggingFailureJob ' \
                 "delayed_job_id=#{job.id} rss_mib=unavailable\n"
      expect(memory_line).to end_with(expected)
    end
  end
end
