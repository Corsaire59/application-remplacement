create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;
select cron.schedule('cpm-alertes','* * * * *',$job$
 select net.http_post(
 url:='https://dmtsbrlxkovmzjeqsfrl.supabase.co/functions/v1/cpm-alertes',
 headers:=jsonb_build_object('Authorization','Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImRtdHNicmx4a292bXpqZXFzZnJsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgwODQxOTIsImV4cCI6MjA5MzY2MDE5Mn0.JmTHNRsSuW0PcPq6k8Kb7fOAXwUv8HF0Q-8LMBGgr2Q','Content-Type','application/json','x-cpm-worker',worker_token::text),
 body:='{}'::jsonb,timeout_milliseconds:=45000
 ) from cpm.config where exists(select from cpm.envois where not termine and disponible<=now())
$job$);
