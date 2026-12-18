# frozen_string_literal: true

module Delayed
  module Plugins
    class JobMemoryLogging < Plugin
      callbacks do |lifecycle|
        lifecycle.after(:perform) do |worker, job|
          log_memory(worker, job)
        end
      end

      def self.log_memory(worker, job)
        sampler = Delayed::MemorySampler.new
        return unless sampler.linux?

        worker.say(
          "DelayedJobMemoryLogging: job_class=#{job_class_name(job)} " \
          "delayed_job_id=#{job.id} rss_mib=#{memory_usage(sampler)}"
        )
      rescue IOError, SystemCallError
        nil
      end

      def self.job_class_name(job)
        payload = job.payload_object
        if defined?(ActiveJob::QueueAdapters::DelayedJobAdapter::JobWrapper) &&
           payload.is_a?(ActiveJob::QueueAdapters::DelayedJobAdapter::JobWrapper)
          payload.job_data.fetch('job_class', payload.class.name)
        else
          payload.class.name
        end
      rescue Delayed::DeserializationError
        'unavailable'
      end

      def self.memory_usage(sampler)
        format('%.2f', sampler.get_memory)
      rescue IOError, SystemCallError, RuntimeError
        'unavailable'
      end

      private_class_method :log_memory, :job_class_name, :memory_usage
    end
  end
end
