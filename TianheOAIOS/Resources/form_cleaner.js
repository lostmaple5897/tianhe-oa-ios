/* 隐藏 OA 表单中残留的 PC 端 打印/添加/删除/签字 按钮，仅保留到达节点的手写签字入口 */
(function () {
    if (window.__thFormCleanerLoaded) return;
    window.__thFormCleanerLoaded = true;

    var style = document.createElement('style');
    style.type = 'text/css';
    style.id = 'th_form_cleaner_style';
    style.textContent = [
        '#MainContent button[controltype="button"],',
        '#MainContent button,',
        '#MainContent .divbutton .btn,',
        '#MainContent .girddivbutton .btn,',
        '#MainContent .divbutton,',
        '#MainContent .girddivbutton { display: none !important; }',
        '#MainContent button.th-node-sign-btn { display: inline-block !important; ' +
        'background: #165DFF !important; color: #fff !important; border: 0 !important; ' +
        'border-radius: 4px !important; padding: 8px 16px !important; ' +
        'font-size: 14px !important; margin: 6px 10px 6px 0 !important; ' +
        'float: right !important; height: auto !important; width: auto !important; }'
    ].join('\n');
    (document.head || document.documentElement).appendChild(style);

    function visible(el) {
        if (!el) return false;
        return el.offsetParent !== null;
    }

    function clean() {
        var root = document.getElementById('MainContent');
        if (!root) return;

        var cand = root.querySelectorAll('button, a.btn, input[type="button"], input[type="submit"]');
        var signBtns = [];
        for (var i = 0; i < cand.length; i++) {
            var b = cand[i];
            // 已保留的签字按钮不再反复隐藏/恢复，避免周期性重排与滑动掉帧
            if (b.getAttribute('data-th-keep') === '1') continue;
            var text = ((b.textContent || b.value || '') + '').replace(/\s+/g, '');
            if (/打印|添加|删除|签字/.test(text)) {
                if (b.getAttribute('data-th-hidden') !== '1') {
                    b.setAttribute('data-th-hidden', '1');
                    b.style.setProperty('display', 'none', 'important');
                }
                if (text.indexOf('签字') >= 0 && !/_Del|_del/.test(b.id || '')) {
                    signBtns.push(b);
                }
            }
        }
        // 折叠因按钮隐藏而变空的按钮行容器
        var wraps = root.querySelectorAll('.divbutton, .girddivbutton');
        for (var j = 0; j < wraps.length; j++) {
            var w = wraps[j];
            if (w.getAttribute('data-th-keep') === '1') continue;
            if (!w.querySelector('input,select,textarea,img,.fa-pencil')) {
                if (w.style.display !== 'none') w.style.setProperty('display', 'none', 'important');
            }
        }

        // 优先使用 H5 原生手写签字入口（fieldAttr 已由服务端按当前节点控制显示/只读）
        var pens = root.querySelectorAll('.fa-pencil, img[src*="handWrite.png"]');
        var hasPen = false;
        for (var k = 0; k < pens.length; k++) {
            if (visible(pens[k])) { hasPen = true; break; }
        }
        // 同时识别服务端渲染的手写签字/印章区域容器，避免重复追加按钮
        if (!hasPen) {
            var boxes = root.querySelectorAll('[id^="toWrite_"],[id^="stamp_"]');
            for (var q = 0; q < boxes.length; q++) {
                if (visible(boxes[q])) { hasPen = true; break; }
            }
        }
        if (hasPen || signBtns.length === 0) return;

        // 若个别表单没有手写签字控件，则保留一个可用的签字按钮（优先当前节点 fieldAttr 可编辑）
        var picked = null;
        for (var m = 0; m < signBtns.length; m++) {
            var sb = signBtns[m];
            var p = sb, stamp = null;
            while (p && p !== root) {
                if (p.getAttribute && p.getAttribute('controltype') === 'stampsign') { stamp = p; break; }
                p = p.parentNode;
            }
            if (stamp) {
                var fa = (stamp.getAttribute('fieldAttr') || '').trim();
                if (fa === '0' || fa === '10' || fa === '') { picked = sb; break; }
            }
        }
        if (!picked) picked = signBtns[0];
        if (picked) {
            picked.removeAttribute('data-th-hidden');
            picked.setAttribute('data-th-keep', '1');
            picked.className += ' th-node-sign-btn';
            picked.style.removeProperty('display');
            if (picked.parentNode && /^(DIV|SPAN)$/.test(picked.parentNode.tagName)) {
                picked.parentNode.setAttribute('data-th-keep', '1');
            }
        }
    }

    clean();
    // 低频兜底 + 节流监听，避免高频 DOM 扫描抢占主线程
    var timer = setInterval(clean, 2500);
    setTimeout(function () { clearInterval(timer); }, 20000);
    if (window.MutationObserver) {
        var pending = false;
        new MutationObserver(function () {
            if (pending) return;
            pending = true;
            setTimeout(function () { pending = false; clean(); }, 300);
        }).observe(document.documentElement || document.body, { childList: true, subtree: true });
    }
})();
