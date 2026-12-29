(function () {
  if (window.__oaReadonlyGuardInstalled) return;
  window.__oaReadonlyGuardInstalled = true;

  // 只读详情下承接表单清理的隐藏样式，避免两个脚本同时扫描 DOM
  (function () {
    var style = document.createElement('style');
    style.textContent = '#MainContent button[controltype="button"],'
      + '#MainContent button,#MainContent .divbutton .btn,'
      + '#MainContent .girddivbutton .btn,#MainContent .divbutton,'
      + '#MainContent .girddivbutton { display: none !important; }';
    (document.head || document.documentElement).appendChild(style);
  })();

  var WRITE_KEYS = [
    'api/WorkFlow/WorkFlowDeal',
    'api/WorkFlow/appGoBack',
    'api/WorkFlow/pressTasks',
    'api/WorkFlow/WaitReadBanjie',
    'api/WorkFlow/Save',
    'api/WorkFlow/Submit',
    'api/Model/ExecSqlReBool',
    'api/Model/ExecProcReBool',
    'api/Model/SaveEFormBusinessData',
    'api/Upload/UploadFile',
    'api/Upload/DeleteFile',
    'api/WorkFlow/handWrite',
    'api/WorkFlow/saveHandWrite'
  ];

  function isWrite(url) {
    var u = String(url || '').toLowerCase();
    for (var i = 0; i < WRITE_KEYS.length; i++) {
      if (u.indexOf(WRITE_KEYS[i].toLowerCase()) >= 0) return true;
    }
    return false;
  }
  function toast() {
    try {
      var d = document.createElement('div');
      d.textContent = '只读模式：不可操作该流程';
      d.style.cssText = 'position:fixed;top:66px;left:50%;transform:translateX(-50%);z-index:99999;'
        + 'background:rgba(11,46,111,.92);color:#fff;padding:9px 16px;border-radius:20px;'
        + 'font-size:13px;box-shadow:0 4px 14px rgba(0,0,0,.2);';
      document.body.appendChild(d);
      setTimeout(function () { if (d.parentNode) d.parentNode.removeChild(d); }, 1800);
    } catch (e) {}
  }

  var origOpen = XMLHttpRequest.prototype.open;
  XMLHttpRequest.prototype.open = function (method, url) {
    if (isWrite(url)) {
      this.__oaReadOnly = true;
      arguments[1] = 'about:blank';
      arguments[0] = 'GET';
    }
    return origOpen.apply(this, arguments);
  };
  var origSend = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.send = function () {
    if (this.__oaReadOnly) {
      toast();
      return;
    }
    return origSend.apply(this, arguments);
  };
  if (window.fetch) {
    var origFetch = window.fetch;
    window.fetch = function (url) {
      if (isWrite(url)) { toast(); return Promise.reject(new Error('readonly')); }
      return origFetch.apply(this, arguments);
    };
  }

  function clean() {
    var root = document.getElementById('MainContent') || document.body;
    var btns = root.querySelectorAll('button,input[type=button],input[type=submit],.btn,.divbutton,.girddivbutton,.fa-pencil');
    for (var i = 0; i < btns.length; i++) {
      var b = btns[i];
      var txt = (b.value || b.textContent || b.getAttribute('title') || '').trim();
      if (txt && /^(提交|同意|批准|驳回|退回|签字|手写签字|删除|添加|打印|撤回|催办|转交|加签|传阅|办理|保存|暂存|退回上一步|结束流程|禁止|领办|会签|分发|知会|办结)$/.test(txt)) {
        if (b.style.display !== 'none') b.style.setProperty('display', 'none', 'important');
      }
    }
    var act = document.getElementById('divApprove') || document.getElementById('approveBtn')
      || document.getElementById('dvInfo') || document.getElementById('btnBar');
    if (act && act.style.display !== 'none') act.style.setProperty('display', 'none', 'important');
    var wraps = root.querySelectorAll('.divbutton, .girddivbutton');
    for (var j = 0; j < wraps.length; j++) {
      var w = wraps[j];
      if (!w.querySelector('input:not([type=button]):not([type=submit]),select,textarea,img')) {
        if (w.style.display !== 'none') w.style.setProperty('display', 'none', 'important');
      }
    }
  }
  var timer = setInterval(clean, 4000);
  setTimeout(function () { clearInterval(timer); }, 12000);
  document.addEventListener('DOMContentLoaded', clean);
  window.addEventListener('load', clean);
  if (window.MutationObserver) {
    var pending = false;
    new MutationObserver(function () {
      if (pending) return;
      pending = true;
      setTimeout(function () { pending = false; clean(); }, 400);
    }).observe(document.documentElement, { childList: true, subtree: true });
  }
})();
