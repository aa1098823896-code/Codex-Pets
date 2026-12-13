"""Create the local, portable measurement report from the checked build."""
from pathlib import Path
import json
root=Path(__file__).resolve().parents[1]
q=root/'QA'
def read(file):return json.loads((q/file).read_text())
old=[1798428,2778824,3050412]
keys=['taotaoyun','lanrongjie','moheng']
names=['桃桃云','蓝绒结','墨衡']
table=read('图集/atlas-audit.json')
def size(key,mode):
    return next(p for p in table if p['id']==key+'-'+mode)['versions'][1]['bytes']
new=[size(key,'pixel') for key in keys]
toy=[size(key,'toy') for key in keys]
measured=read('offscreen.json')
paced=read('cadence.json')
poses=read('poses.json')
touch=read('interaction.json')
launch=read('launch.json')
pixels=read('pixel-match.json')
film=read('movie.json')
audio=read('audio.json')
app=read('pixel-screen.json')
lines=[]
def line(s=''):lines.append(s)
line('# 三小只 · 验收记录')
line()
line('## 1.0.1 · 重复启动与窗口演示')
line()
assert launch['primary_owners']==1 and launch['crash_recovery'] and launch['clean_restart']
assert touch['layout_after_demo'] and touch['switch_mid_relay'] and touch['hidden_panels_paused'] and touch['hidden_desktop_stays_hidden']
line(f'- [启动测试](QA/launch.json)使用同一套启动代码，在 {launch["physical_paths"]} 个不同路径同时拉起 {launch["concurrent_starts"]} 个测试进程。只有 {launch["primary_owners"]} 个获得控制权。跨路径唤回 {launch["successful_reopens"]} 次，静默启动、正常重开、异常退出后重开均通过。')
line(f'- [演示测试](QA/interaction.json)覆盖两种画风的 {touch["window_only_solo_actions"]} 个单人动作组合，以及 {touch["window_only_group_samples"]} 个接力与合奏时间点。确认桌宠窗口收起、刷新暂停、桌面星星收起、接力中途切换继续、排排站不移动桌宠、关闭小屋恢复原显示选择和位置。')
assert touch['edge_drop_clear'] and touch['movement_cancelled_during_demo']
scales='、'.join(f'{k:.0%}' for k in touch['tested_scales'])
line(f'- 在 {scales} 四档大小下模拟每秒 60、120、240 次刷新，两只相向跑动的 {touch["opposing_run_checks"]:,} 次间距检查均通过。另核对了靠近屏幕边缘拖放时避开第三只，以及走动和抛接中进入演示后回到待机。')
line('- 在本机关闭小屋后，从构建目录再次启动，安装版原进程唤回一个小屋，仍有三个桌宠窗口。开启演示并播放星星接力时只显示小屋，桌面宠物和星星窗口均为零。测试前后保存的用户设置相同。')
line()
line('以下帧率数据来自原有画面与性能测试。此次修改集中在启动、窗口显示和演示控制，未重新测量物理屏幕帧率。')
line()
line(f'本机 {app["device"]}（苹果芯片），屏幕 {app[keys[0]]["screen_hz"]} Hz（每秒刷新次数），屏幕像素倍率 {app["screen_scale"]}，桌宠大小 {app["scale"]:.0%}。每次实测同时显示三个桌宠窗口，使用连续绕圈的模拟视线目标。')
line()
line('## 物理屏幕')
line()
line('帧率取自图形系统实际显示每一帧的时间戳。长间隔指超过 1.5 个名义刷新周期的相邻显示间隔。本机为 60 Hz，没有实测 120 Hz 物理屏幕。')
line()
line('| 画风 | 实测时长 | 每只实际显示帧数 | 平均帧率 | 95% 帧间隔不超过 | 长间隔 | 图形错误 |')
line('| --- | ---: | ---: | ---: | ---: | ---: | ---: |')
for kind,name in [('pixel','像素'),('toy','立体')]:
    j=read(kind+'-screen.json')
    ticks=[j[k] for k in keys]
    fps=sum(t['presented_fps'] for t in ticks)/3
    frames=' / '.join(str(t['presented']) for t in ticks)
    line(f'| [{name}](QA/{kind}-screen.json) | {j["duration_s"]:.2f} 秒 | {frames} | {fps:.2f} | {max(t["p95_gap_ms"] for t in ticks):.3f} 毫秒 | {sum(t["long_gaps"] for t in ticks)} | {sum(t["gpu_errors"] for t in ticks)} |')
line()
line('帧数顺序为桃桃云、蓝绒结、墨衡。显示一帧和人物轮廓改变是两件事。像素版在整数网格上绘制，呼吸时若位移还没跨过一格，相邻帧的局部像素可以相同。应用根据每次屏幕刷新的目标时刻计算姿态，换屏会重新读取刷新上限。')
line()
load=[]
for kind in ['pixel','toy']:
    trial=read('额外测试/高负载/'+kind+'-screen.json')
    load.append(sum(trial[k]['presented_fps'] for k in keys)/3)
line(f'较早一次系统高负载测试中，像素版平均 {load[0]:.1f} 帧/秒，立体版平均 {load[1]:.1f} 帧/秒。那一轮也使用三个窗口，记录保存在 [高负载样本](QA/额外测试/高负载)。它与最终轮的系统负载、执行版本不同，不能用两轮之差推算优化倍数。切换画风、系统繁忙、温控和可变刷新率都可能影响交付节奏。')
line()
line('这组实测只包括桌面三只。另开小屋的大预览和小剧场会增加绘制量。实操时小屋的每秒读数曾显示 47、52 和 60 帧，属于单次读数，不能当作全程平均。')
line()
line('## 每秒 120 次的离屏测试')
line()
line('一个刷新周期为 8.33 毫秒。第一组用一张 1242 × 432 的目标画布一次绘制三只，覆盖 40 种状态，每种取 24 个相位。第二组按时钟间隔提交三张独立的 414 × 432 画布，连续运行约 12 秒，包含视线、招牌动作、翻转和合奏。第二组从计划开始时刻算到图形处理完成，包含线程唤醒延迟。两组都不经过窗口合成器和物理面板。')
line()
line('| 画风 | 单画布 95% 耗时 | 单画布按时数 | 三画布定时 95% 耗时 | 三画布按时数 | 按时比例 |')
line('| --- | ---: | ---: | ---: | ---: | ---: |')
for kind,name in [('pixel','像素'),('toy','立体')]:
    b=measured[kind]
    c=paced[kind]
    n=c['timed_batches']
    good=n-c['batches_over_8_33_ms']
    line(f'| {name} | {b["wall_ms"]["p95"]:.2f} 毫秒 | {b["within_120hz_budget"]}/{b["total_samples"]} | {c["scheduled_to_finished_ms"]["p95"]:.2f} 毫秒 | {good}/{n} | {good/n:.2%} |')
line()
line('三画布测试期间，桌面上还有一套已启动的小屋和三只宠物。另做了三轮交替测试，分开提交那轮两种画风分别超时 1 次和 20 次。合并提交的两轮分别超时 298 和 41 次、2 和 32 次。结果随系统调度波动，未见合并提交稳定占优，应用保留独立窗口时钟。')
line()
line('[单画布数据](QA/offscreen.json) · [三画布定时数据](QA/cadence.json) · [额外测试](QA/额外测试)')
line()
line('## 站姿和交互')
line()
line(f'- 检查中性站姿、待机呼吸、十六向环视、鼠标跟随和主动环视，共 {poses["level_checks"]:,} 次。头部局部横轴在屏幕上的最大偏角为 {poses["max_abs_neutral_head_roll_deg"]}°。缩略图直接从中性站姿生成。刻意设计的表情、跑步和翻转可有侧倾。')
line(f'- 按每秒 120 个时间点检查 {poses["poses_120hz"]:,} 个姿态，抽取 {poses["pixel_samples"]:,} 个像素样本核对边界。按约每秒 10 个时间点检查连通性，出现分离的样本为 {poses["samples_with_multiple_components"]} 个。')
line(f'- 检查 {touch["touch_checks"]:,} 个屏幕坐标与着色像素的对应关系。两套画风的 7 种小剧场玩法均通过。六种模拟刷新率共接住 {touch["stars_caught"]:,} 颗星，重复点击同一颗不会重复计分。验证合奏和接力结束后恢复自定义位置和可见性。')
line(f'- 离线检查 {audio["clipCount"]} 段程序合成的声音，包含 {audio["trioNotes"]} 个音符的三重奏。默认静音。演示片时长 {film["duration"]} 秒，解码核对 {film["videoSamples"]:,} 帧的时间戳，每秒 {film["fps"]} 帧，含一条配乐音轨。')
line()
line('[姿态](QA/poses.json) · [交互](QA/interaction.json) · [声音](QA/audio.json) · [视频](QA/movie.json)')
line()
line('## 宠物图集')
line()
line('每个角色有两个画风，各有 73 格和 74 格两种布局，合计 12 份校验。全部采用透明无损图集。两种布局的共用帧逐像素相同，经典版的额外中性帧与首帧相同。')
line()
line('| 角色 | 原版字节 | 新像素版字节 | 新立体版字节 |')
line('| --- | ---: | ---: | ---: |')
for i,name in enumerate(names):
    line(f'| {name} | {old[i]:,} | {new[i]:,} | {toy[i]:,} |')
line(f'| 合计 | {sum(old):,} | {sum(new):,} | {sum(toy):,} |')
line()
line(f'同为经典版布局，新像素图集的字节数为原来的 {sum(new)/sum(old):.2%}，体积缩小 {1-sum(new)/sum(old):.2%}。原宿主与独立应用没有相同的运行基准，无法证实性能提高一万倍。')
line()
line(f'最终像素绘制器与经典版图集的 {pixels["images"]} 帧、{pixels["rgba_pixels"]:,} 个像素逐一比对，差异为 {pixels["differences"]}。三名独立观察者对六套未标方向的成对图各判读 168 次，合计 504/504 正确。')
line()
line('连续性检查保留了原始提醒。桃桃云和蓝绒结的像素版在少数斜向切换时，变化像素数高于相邻平均，逐格复核后保留离散像素台阶。墨衡的角和耳之间有通向背景的留白，对标记的 18 行做四方向连通检查，未发现封闭透明孔。')
line()
line('[图集复核](QA/图集/atlas-audit.json) · [每份文件的校验值](QA/图集/summary.json) · [逐像素校验](QA/pixel-match.json)')
(root/'验收.md').write_text('\n'.join(lines)+'\n')
