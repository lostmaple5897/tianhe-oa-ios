/* 清理 OA 表单模板冗余的「默认标题」字段行（仅隐藏预设占位字段，不动业务数据与真实流程标题） */
(function () {
    if (window.__thDefaultFieldCleaner) return;
    window.__thDefaultFieldCleaner = true;

    function closest(el, selector, stop) {
        var cur = el;
        while (cur && cur.nodeType === 1 && cur !== stop) {
            if (cur.matches ? cur.matches(selector) :
                (cur.msMatchesSelector ? cur.msMatchesSelector(selector) : false)) return cur;
            cur = cur.parentNode;
        }
        return null;
    }

    function isDefaultLabel(text) {
        var s = String(text || '').replace(/[\s*:：*＊]/g, '');
        return /^默认(流程)?标题\d*$/.test(s);
    }

    function cleanRoot(root) {
        if (!root) return;
        var labels = root.querySelectorAll('.name, label, .item-title, .form-group > span, .form-control > span');
        for (var i = 0; i < labels.length; i++) {
            var lab = labels[i];
            if (!isDefaultLabel(lab.textContent)) continue;
            var row = closest(lab, '.form-control', root)
                || closest(lab, 'li', root)
                || closest(lab, 'tr', root)
                || closest(lab, '.form-group', root);
            if (!row || row === root || row.id === 'MainContent' || row.id === 'table-view'
                || row.id === 'InputCtrl' || row.id === 'table-contain') continue;
            // 真实流程标题输入框绝不能隐藏
            if (row.querySelector && row.querySelector('#tit-input')) continue;
            if (row.getAttribute('data-th-default-field') === '1') continue;

            // 解除隐藏字段的必填校验，避免 OA 自带 checkForm 因空值阻止提交
            var musts = row.querySelectorAll('.must');
            for (var m = 0; m < musts.length; m++) {
                musts[m].className = musts[m].className.replace(/\bmust\b/g, 'th-must-off');
            }
            row.setAttribute('data-th-default-field', '1');
            row.style.setProperty('display', 'none', 'important');
        }
    }

    function clean() {
        cleanRoot(document.getElementById('MainContent'));
        cleanRoot(document.getElementById('InputCtrl'));
    }

    clean();
    var tries = 0;
    var timer = setInterval(function () {
        clean();
        if (++tries >= 40) clearInterval(timer);
    }, 400);
    setTimeout(function () { clearInterval(timer); }, 20000);
    if (window.MutationObserver) {
        var pending = false;
        new MutationObserver(function () {
            if (pending) return;
            pending = true;
            setTimeout(function () { pending = false; clean(); }, 150);
        }).observe(document.documentElement || document.body, { childList: true, subtree: true });
    }
})();
