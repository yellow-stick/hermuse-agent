/// Agent panel and computer surfaces.
const Map<String, String> panelZh = {
  // Common actions and states.
  'Cancel': '取消',
  'Save': '保存',
  'Saving…': '正在保存…',
  'Retry': '重试',
  'Close': '关闭',
  'Done': '完成',
  'Connected': '已连接',
  'Working': '工作中',
  'Failed': '失败',

  // Profile panel chrome.
  'Close panel': '关闭面板',
  '{name} avatar': '{name} 形象',
  'Edit avatar and name': '编辑形象和名称',
  'Open computer': '打开电脑',
  'Profile sections': '面板分区',
  'Stop': '停止',
  'Stop {title}': '停止 {title}',

  // Panel tabs and their empty states.
  'Activity': '活动',
  'Approvals': '审批',
  'Upcoming': '日程',
  'Identity': '身份',
  'Nothing yet': '还没有内容',
  'No approvals yet': '暂无待审批项',
  'Nothing scheduled': '暂无日程',
  "Couldn't load activity: {error}": '无法加载活动：{error}',

  // Activity tab.
  'Now': '正在进行',
  'Main chat': '主聊天',
  'New chat': '新聊天',
  'Pending': '待处理',
  'Open approval in {title}': '在「{title}」中打开审批',
  'Today': '今天',
  'Yesterday': '昨天',
  'Monday': '星期一',
  'Tuesday': '星期二',
  'Wednesday': '星期三',
  'Thursday': '星期四',
  'Friday': '星期五',
  'Saturday': '星期六',
  'Sunday': '星期日',

  // Upcoming tab.
  "Couldn't load upcoming items: {error}": '无法加载日程：{error}',
  'Ask your agent: "Every morning at 8, send me…"': '对智能体说：「每天早上 8 点，给我发…」',
  'Reminders': '提醒',
  'Daily': '每天',
  'Weekly': '每周',
  'Other recurring': '其他重复',
  'Heartbeat': '心跳',
  'Paused': '已暂停',
  "The scheduler isn't running on this server: scheduled items "
          'only run when started here until it runs again.':
      '此服务器上的调度器没有运行：在它恢复之前，计划项目只在手动启动时才执行。',

  // One scheduled job's sheet.
  'Scheduled item': '计划项目',
  'This item is no longer scheduled.': '此项目已不在计划中。',
  'Pause': '暂停',
  'Resume': '恢复',
  'Run now': '立即运行',
  'Delete': '删除',
  'Pausing…': '正在暂停…',
  'Resuming…': '正在恢复…',
  'Running…': '正在运行…',
  'Deleting…': '正在删除…',
  'Schedule': '计划',
  'Next run': '下次运行',
  'Not scheduled': '未安排',
  'Run history': '运行历史',
  'Delete this item?': '删除此项目？',
  '“{name}” stops running and is removed from this '
          "Hermes. This can't be undone.":
      '「{name}」将停止运行，并从此 Hermes 中移除。此操作无法撤销。',
  'Has not run yet': '尚未运行',
  "Couldn't load the run history: {error}": '无法加载运行历史：{error}',
  'Loading runs…': '正在加载运行记录…',
  'Running': '运行中',
  'Loading upcoming items…': '正在加载日程…',

  // Identity tab.
  'Name': '名称',
  'Edit': '编辑',
  'Edit {name}': '编辑 {name}',
  'Open SOUL.md': '打开 SOUL.md',
  'Open memory': '打开记忆',
  '{label}, updated {date}': '{label}，更新于 {date}',
  'ACCESS WITH CARE': '请谨慎编辑',

  // SOUL and memory editors.
  'Close {title}': '关闭 {title}',
  'About this file': '关于此文件',
  "Couldn't load SOUL.md: {error}": '无法加载 SOUL.md：{error}',
  'Preview': '预览',
  "This is your agent's persona. It shapes every conversation; edit it "
          'any time.':
      '这是智能体的人格设定，它影响每一次对话；随时都可以修改。',
  'Memory': '记忆',
  'What your agent remembers about your life': '智能体记住的关于你生活的事',
  'Your profile': '你的档案',
  "Couldn't load the memory: {error}": '无法加载记忆：{error}',
  "Couldn't save: {error}": '无法保存：{error}',
  "This is your agent's long-term memory: facts and preferences "
          'worth keeping, gathered from your conversations. It can be out of '
          'date; edit anything or ask your agent to forget something.':
      '这是智能体的长期记忆：从你的对话中收集、值得保留的事实与偏好。'
      '它可能已经过时；你可以修改任何内容，或让智能体忘掉某些事。',
  'No entries yet.': '暂无条目。',
  '{file} entry {index}': '{file} 第 {index} 条',
  'Something worth remembering': '值得记住的事',
  'Delete {file} entry {index}': '删除 {file} 第 {index} 条',
  'Delete entry': '删除条目',
  'Add entry': '添加条目',
  'Add {file} entry': '添加 {file} 条目',

  // The agent's computer.
  'Browser session': '浏览器会话',
  'Browser session viewer': '浏览器会话视图',
  'Browser session canvas': '浏览器会话画面',
  'Close browser session panel': '关闭浏览器会话面板',
  'Browser': '浏览器',
  'Desktop': '桌面',
  'Take control of the browser': '接管浏览器',
  'Hand browser control back to the assistant': '把浏览器控制权交还给智能体',
  "You're in control": '你正在控制',
  'Controlled from another device': '正由其他设备控制',
  'Completed': '已完成',
  'Open browser windows': '打开的浏览器窗口',
  'Browser window: {host}': '浏览器窗口：{host}',
  'Browser window: {host}, Completed': '浏览器窗口：{host}，已完成',
  'Close browser window: {host}': '关闭浏览器窗口：{host}',
  'Set up Docker': '设置 Docker',
  "Docker is not installed on the Hermes computer.": 'Hermes 电脑上没有安装 Docker。',
  'Docker is installed but not running. Start Docker to continue.':
      'Docker 已安装但没有运行。请启动 Docker 后继续。',
  "Preparing the agent's computer…": '正在准备智能体的电脑…',
  "The agent's computer could not start.": '智能体的电脑无法启动。',
  'Install the Hermuse plugin on this Hermes to see its browser.':
      '在此 Hermes 上安装 Hermuse 插件即可查看它的浏览器。',
  'Loading browser task': '正在加载浏览器任务',
  'Preparing browser preview': '正在准备浏览器预览',
  "Can't reach the agent's computer.": '无法连接到智能体的电脑。',
  "Lost the connection to the agent's computer.": '与智能体电脑的连接已断开。',
};
