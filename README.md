[root@iZ2ze0a2wqujwauny6xihuZ admin]# curl "http://127.0.0.1:8010/health"
{"ok": true, "connected": false}[root@iZ2ze0a2wqujwauny6xihuZ admin]# curl "http://127.0.0.1:8010/bars?symbol=EG0%period=15"
{"error": "ValueError: 不支持的K线周期: 0"}[root@iZ2ze0a2wqujwauny6xihuZ admin]# cd futures-deploy/futures-monitor/
[root@iZ2ze0a2wqujwauny6xihuZ futures-monitor]# tail -n 50 logs/tqdata.log
    self._setup_connection()  # 初始化通讯连接
    ^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 3662, in _setup_connection
    with lzma.open(os.path.join(dir_path, "expired_quotes.json.lzma"), "rt", encoding="utf-8") as f:
         ^^^^^^^^^
AttributeError: 'NoneType' object has no attribute 'open'
/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/urllib3/util/retry.py:276: RuntimeWarning: coroutine 'TqApi._notify_watcher' was never awaited
  self.remove_headers_on_redirect = frozenset(
RuntimeWarning: Enable tracemalloc to get the object allocation traceback
2026-12-21 20:05:31,895 [ERROR] asyncio: Task was destroyed but it is pending!
task: <Task pending name='Task-2' coro=<TqApi._notify_watcher() running at /home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py:4113> cb=[TqBaseApi._on_task_done()]>
2026-12-21 20:05:32,323 [ERROR] monitor.tqdata: 天勤行情请求失败 EG0 1
Traceback (most recent call last):
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 122, in fetch
    self._ensure_api()
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 96, in _ensure_api
    self.api = TqApi(
               ^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 311, in __init__
    self._setup_connection()  # 初始化通讯连接
    ^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 3662, in _setup_connection
    with lzma.open(os.path.join(dir_path, "expired_quotes.json.lzma"), "rt", encoding="utf-8") as f:
         ^^^^^^^^^
AttributeError: 'NoneType' object has no attribute 'open'
2026-12-21 20:05:32,324 [ERROR] monitor.tqdata: 天勤服务请求失败: /bars?symbol=EG0&period=1
Traceback (most recent call last):
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/management/commands/run_tqdata.py", line 44, in do_GET
    bars = self.provider.fetch(symbol, period)
           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 122, in fetch
    self._ensure_api()
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 96, in _ensure_api
    self.api = TqApi(
               ^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 311, in __init__
    self._setup_connection()  # 初始化通讯连接
    ^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 3662, in _setup_connection
    with lzma.open(os.path.join(dir_path, "expired_quotes.json.lzma"), "rt", encoding="utf-8") as f:
         ^^^^^^^^^
AttributeError: 'NoneType' object has no attribute 'open'
2026-12-21 20:06:34,432 [ERROR] monitor.tqdata: 天勤服务请求失败: /bars?symbol=EG0%period=15
Traceback (most recent call last):
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/management/commands/run_tqdata.py", line 44, in do_GET
    bars = self.provider.fetch(symbol, period)
           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 117, in fetch
    raise ValueError(f"不支持的K线周期: {period}")
ValueError: 不支持的K线周期: 0
