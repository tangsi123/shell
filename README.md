[root@iZ2ze0a2wqujwauny6xihuZ admin]# curl "http://127.0.0.1:8010/health"
{"ok": true, "connected": false}[root@iZ2ze0a2wqujwauny6xihuZ admin]# curl "http://127.0.0.1:8010/bars?symbol=EG0%period=15"
{"error": "ValueError: 不支持的K线周期: 0"}[root@iZ2ze0a2wqujwauny6xihuZ admin]# tail -n 50 logs/tqdata.log
tail: cannot open 'logs/tqdata.log' for reading: No such file or directory
[root@iZ2ze0a2wqujwauny6xihuZ admin]# cd futures-deploy/futures-monitor/
[root@iZ2ze0a2wqujwauny6xihuZ futures-monitor]# tail -n 50 logs/tqdata.log
               ^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 311, in __init__
    self._setup_connection()  # 初始化通讯连接
    ^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 3617, in _setup_connection
    self._logger.debug("process start", product="tqsdk-python", version=__version__, os=platform.platform(),
  File "/usr/local/lib/python3.11/logging/__init__.py", line 1477, in debug
    self._log(DEBUG, msg, args, **kwargs)
TypeError: Logger._log() got an unexpected keyword argument 'product'
2026-12-21 19:57:21,408 [ERROR] monitor.tqdata: 天勤行情请求失败 EG0 15
Traceback (most recent call last):
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 122, in fetch
    self._ensure_api()
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 96, in _ensure_api
    self.api = TqApi(
               ^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 311, in __init__
    self._setup_connection()  # 初始化通讯连接
    ^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 3617, in _setup_connection
    self._logger.debug("process start", product="tqsdk-python", version=__version__, os=platform.platform(),
  File "/usr/local/lib/python3.11/logging/__init__.py", line 1477, in debug
    self._log(DEBUG, msg, args, **kwargs)
TypeError: Logger._log() got an unexpected keyword argument 'product'
2026-12-21 19:57:21,409 [ERROR] monitor.tqdata: 天勤服务请求失败: /bars?symbol=EG0&period=15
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
  File "/home/admin/futures-deploy/futures-monitor/.venv/lib/python3.11/site-packages/tqsdk/api.py", line 3617, in _setup_connection
    self._logger.debug("process start", product="tqsdk-python", version=__version__, os=platform.platform(),
  File "/usr/local/lib/python3.11/logging/__init__.py", line 1477, in debug
    self._log(DEBUG, msg, args, **kwargs)
TypeError: Logger._log() got an unexpected keyword argument 'product'
2026-12-21 19:57:50,369 [ERROR] monitor.tqdata: 天勤服务请求失败: /bars?symbol=EG0%period=15
Traceback (most recent call last):
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/management/commands/run_tqdata.py", line 44, in do_GET
    bars = self.provider.fetch(symbol, period)
           ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/admin/futures-deploy/futures-monitor/backend/monitor/services/tq_provider.py", line 117, in fetch
    raise ValueError(f"不支持的K线周期: {period}")
ValueError: 不支持的K线周期: 0
