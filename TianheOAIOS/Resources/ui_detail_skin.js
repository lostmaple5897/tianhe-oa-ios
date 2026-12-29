/* 流程详情 / 表单 / 发起子页统一皮肤：纯 CSS 覆盖，不改变任何 DOM、事件与业务逻辑 */
(function () {
    if (document.getElementById('th_detail_skin')) return;
    if (!document.body) {
        document.addEventListener('DOMContentLoaded', function () { apply(); });
        return;
    }
    apply();

    function apply() {
        if (document.getElementById('th_detail_skin')) return;
        var st = document.createElement('style');
        st.type = 'text/css';
        st.id = 'th_detail_skin';
        st.textContent = [
            /* 与列表页、查询页、我的页一致的底色与强调色 */
            'html,body,.page,.content,.out-work{background:#F4F6F9!important;color:#1F2D3D!important;',
            'font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Microsoft YaHei",sans-serif!important}',
            '.bar-nav,.bar-header-secondary{background:#fff!important;border:0!important;',
            'border-bottom:1px solid #E4EAF0!important}',
            '.bar-nav .title{color:#1F2D3D!important;font-weight:600!important}',
            '.bar-nav .fa-chevron-left,.bar-nav .pull-left .fa{color:#165DFF!important}',
            '.bar-header-secondary .tab-item span{color:#6B7C93!important}',
            '.bar-header-secondary .tab-item.active span{color:#165DFF!important;font-weight:700!important}',

            /* 搜索行：白底圆角，青绿按钮 */
            '.ui-search-wrap,.ui-search-bg,.endSearch{background:#fff!important;',
            'border:1px solid #E4EAF0!important;border-radius:10px!important;color:#1F2D3D!important}',
            '.ui-searchbar .fa-search{color:#165DFF!important}',
            '.ui-searchbar-cancel{background:#165DFF!important;color:#fff!important;border:0!important;',
            'border-radius:7px!important;font-weight:600!important}',
            '.ui-searchbar-input input{color:#1F2D3D!important}',

            /* 表单主表与从表：白色圆角卡片 + 浅灰描边 */
            '#table-view,.table-view{background:#fff!important;margin:10px 12px!important;',
            'border:1px solid #E4EAF0!important;border-radius:12px!important;overflow:hidden!important}',
            '.table-view-cell{background:#fff!important;border-bottom:1px solid #EDF1F6!important}',
            '.table-view-cell:last-child{border-bottom:0!important}',
            '.table-view-cell .name{color:#6B7C93!important;font-size:13px!important;padding:14px 0!important}',
            '#table-contain,.u-transactor-detail,.deptInfo,.vacation-process-wrap,.opinion{',
            'background:#fff!important;border:1px solid #E4EAF0!important;border-radius:12px!important;',
            'margin:10px 12px!important;color:#1F2D3D!important}',
            '.item-form .require{color:#6B7C93!important}',
            '.form-control,.form-group{color:#1F2D3D!important}',
            '.form-control input,.form-control textarea,.form-group input,.form-group textarea,',
            'input[type=text],input[type=search],textarea{color:#1F2D3D!important;background:#fff!important;',
            'border:1px solid #E4EAF0!important;border-radius:6px!important;font-size:14px!important}',
            '.form-control.active{border-color:#165DFF!important}',
            '.must{color:#F04438!important}',

            /* 办理提示条 */
            '.nextContent{background:#EAF2FF!important;color:#0B4FD9!important;',
            'margin:10px 12px!important;padding:10px 12px!important;border:0!important;',
            'border-radius:10px!important;font-size:13px!important}',

            /* 底部操作栏与按钮：青绿主色 */
            '.bar-tab{background:#fff!important;border-top:1px solid #E4EAF0!important}',
            '.bar-tab .tab-item.active{background:#EAF2FF!important}',
            '.bar-tab .tab-item.active span,.tab-item.active span{color:#165DFF!important;font-weight:700!important}',
            '.tab-item span{color:#6B7C93!important}',
            '.btn,.btn-block{border-color:#E4EAF0!important;border-radius:8px!important;font-weight:600!important}',
            '.btn-primary,.btn-primary.active,.btn-primary:active,.btn-positive,.btn-positive.active,.btn-positive:active{',
            'background-color:#165DFF!important;border-color:#165DFF!important;color:#fff!important}',
            '.btn-outlined.btn-primary{background:#fff!important;color:#165DFF!important;border-color:#165DFF!important}',
            '.btn-link,.btn-link.active{color:#165DFF!important}',
            '.btn-negative,.btn-negative.active{background-color:#F04438!important;border-color:#F04438!important;color:#fff!important}',
            '.add-btn,.add-btn>i{background-color:#165DFF!important;color:#fff!important;border-color:#165DFF!important}',

            /* 空态、提示与详情区块 */
            '.ui-notice i{display:block!important;width:68px!important;height:68px!important;',
            'line-height:68px!important;border-radius:50%!important;background:#EAF2FF!important;',
            'color:#165DFF!important;font-size:30px!important;margin:0 auto 16px!important;text-align:center!important}',
            '.ui-notice p{color:#6B7C93!important;font-size:13px!important}',
            '.ui-tooltips-guide{background:#EAF2FF!important;color:#0B4FD9!important}',
            '.ui-tooltips-success{background:#EAF2FF!important;color:#0B4FD9!important}',
            '.list-wrap{margin:10px 12px!important;background:#fff!important;border:1px solid #E4EAF0!important;',
            'border-radius:12px!important;overflow:hidden!important}',
            '.list-wrap .list-title{background:#fff!important;color:#1F2D3D!important;font-weight:600!important}',
            '.list-wrap .spanNum{background:#EAF2FF!important;color:#0B4FD9!important}',
            '.process-list .process-list-left-green,.process-list .process-list-left-orange,',
            '.process-list .process-list-left-gray{background:#EAF2FF!important}',
            '.th-return-tag{color:#F04438!important;font-weight:700!important;margin-left:4px!important}',

            /* 签字框 / 手写签字入口：保持原显示逻辑，仅统一蓝色外观 */
            '[id^="toWrite_"],[id^="stamp_"],[controltype="stampsign"]{background:#fff!important;',
            'border:1px solid #DCE5F3!important;border-radius:8px!important}',
            '.fa-pencil,img[src*="handWrite.png"]{color:#165DFF!important}',
            '#MainContent button.th-node-sign-btn{background:#165DFF!important;color:#fff!important;',
            'border:0!important;border-radius:8px!important;padding:8px 16px!important;',
            'font-size:14px!important;font-weight:600!important;display:inline-block!important;',
            'height:auto!important;width:auto!important}'
        ].join('\n');
        (document.head || document.documentElement).appendChild(st);
    }
})();
