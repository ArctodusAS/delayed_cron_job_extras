# Delayed cron job exras

## Count consecutive cron failures

For cron jobs, `attempts` counts consecutive failed runs and resets to `0` after a successful run. Runs are still scheduled on the cron cadence, and non-cron retry behavior is unchanged.

## Track running time and memory usage:  

initializers/delayed_job.rb:
```
Delayed::Worker.plugins << Delayed::Plugins::JobTracker
```

Migration:  
```
add_column :delayed_jobs, :last_run_took, :float
add_column :delayed_jobs, :last_run_mem_mb, :float
```

## Log worker memory after each job

Register this plugin in the Delayed Job initializer:

```ruby
Delayed::Worker.plugins << Delayed::Plugins::JobMemoryLogging
```

On Linux, the worker log gets a `DelayedJobMemoryLogging:` line with the job class, Delayed Job ID, and worker RSS in MiB after each attempt. The worker prefix includes its PID.

## Keep jobs in sync:  

Put the cron jobs in app/jobs/cron/  

```
desc "Setup delayed job cron tasks"
task :cron_setup => :environment do
  puts "Updating delayed cron job "
  Delayed::JobMaintainer.update_jobs
end
```

Capistrano example:  
```
after "delayed_job:restart", "deploy:cron_setup"
```

Priority must be specified:  
```
Delayed::Worker.queue_attributes = {
  default: { priority: 0 },
  low_priority: { priority: 10 }
}
```
Set cron config automatically when a job is enqueued:  

```
class ApplicationJob < ActiveJob::Base
  def self.cron; end

  before_enqueue do |job|
    job.cron = self.class.cron
  end
end
```
Specify cron in the job classes:  
```
class MyRepeatedJob < ApplicationJob
  def self.cron
    '0 11 * * *'
  end

  def perform
  end
end
```
