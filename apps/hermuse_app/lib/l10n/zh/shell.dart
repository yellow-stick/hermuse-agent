/// Instance management, welcome screens and updates.
const Map<String, String> shellZh = {
  // Navigation rail.
  'Chat': '聊天',
  'Feed': '动态',
  'Ideas': '灵感',
  'Goals': '目标',
  'Library': '库',
  'Settings': '设置',
  'Open {name}': '打开 {name}',

  // Common actions and states.
  'Cancel': '取消',
  'Save': '保存',
  'Retry': '重试',
  'Try again': '重试',
  'Close': '关闭',
  'Later': '稍后',
  'Download': '下载',
  'Copy': '复制',
  'Copied': '已复制',
  'Show': '显示',
  'Hide': '隐藏',
  'Check': '检查',
  'Checking…': '正在检查…',
  'Connected': '已连接',
  'Connecting…': '正在连接…',
  'Reconnecting…': '正在重新连接…',
  'Error': '错误',
  'Idle': '空闲',
  'Instances': '实例',
  'Default': '默认',
  'Name': '名称',
  'Username': '用户名',
  'Password': '密码',
  'Password hidden': '密码已隐藏',
  'Session token': '会话令牌',
  'Dashboard username': '控制台用户名',
  'Instance name': '实例名称',
  'Instance URL': '实例网址',
  'Sign in': '登录',
  'Signing in…': '正在登录…',
  'Open chat': '打开聊天',
  'Model accounts': '模型账户',
  "What's installed": '已安装内容',
  'Rename': '重命名',
  'Make default': '设为默认',
  'Run setup again': '重新运行设置',
  'Uninstall from server…': '从服务器卸载…',
  'Uninstall from this computer…': '从这台电脑卸载…',
  'Remove from Hermuse': '从 Hermuse 中移除',
  'More actions': '更多操作',
  'More actions for {name}': '{name} 的更多操作',
  'Remove': '移除',
  'Open web app': '打开网页应用',
  'Connect with SSH instead': '改用 SSH 连接',
  'Save and connect': '保存并连接',
  'Add a Hermes': '添加 Hermes',
  'Connect to a machine': '连接一台机器',
  'Install Hermes on this computer': '在这台电脑上安装 Hermes',
  'Review local installation': '检查本地安装',
  'This computer': '这台电脑',
  'this computer': '这台电脑',
  'the server': '服务器',

  // Welcome screen.
  'A Hermes already running on a server or another computer.':
      '已在服务器或另一台电脑上运行的 Hermes。',
  'Use a server or another computer, with or without Hermes.':
      '使用服务器或另一台电脑，无论上面是否已有 Hermes。',
  'Hermuse installs it here and keeps it running for you.':
      'Hermuse 会在这里安装它，并为你保持运行。',
  "Hi, I'm Hermuse": '你好，我是 Hermuse',
  'I run on your own Hermes Agent. How do you want to start?':
      '我运行在你自己的 Hermes Agent 上。你想怎么开始？',

  // Instances screen.
  'Hermes instances': 'Hermes 实例',
  'The Hermes you chat with and the state of each connection.':
      '你用来聊天的 Hermes，以及每个连接的状态。',
  'Close instances': '关闭实例',
  'No instances yet. Add one to start chatting.': '还没有实例。添加一个即可开始聊天。',
  'Could not load instances: {error}': '无法加载实例：{error}',
  'Signed out': '已退出登录',
  'Signing in as {name}…': '正在以 {name} 登录…',
  'Signed in as {name}': '已以 {name} 登录',
  'Enter your username and password.': '请输入用户名和密码。',
  'Name must be 1–64 characters': '名称长度须为 1–64 个字符',
  'That name is already used': '该名称已被使用',
  'Could not remove it: {error}': '无法移除：{error}',
  'Remove “{name}” from Hermuse?': '要从 Hermuse 中移除「{name}」吗？',
  'Hermuse forgets this connection and the sign-in saved for it in this app. '
          'Nothing is deleted on {where}: Hermes, its chats and its data stay '
          'as they are.':
      'Hermuse 会忘记此连接以及本应用为它保存的登录信息。'
      '{where}上不会删除任何内容：Hermes、它的聊天和数据都保持原样。',

  // Add-instance flow.
  'Connect to this computer': '连接这台电脑',
  'This computer already has a running dashboard. Sign in with its existing '
          'account. Nothing will be reinstalled or restarted.':
      '这台电脑上已有正在运行的控制台。请用现有的账户登录。'
      '不会重新安装或重启任何内容。',
  'Paste the web address of your Hermes dashboard.': '粘贴你的 Hermes 控制台网址。',
  'Enter a valid http(s) URL': '请输入有效的 http(s) 网址',
  'This Hermes needs a login Hermuse does not support ({providers}).':
      '这个 Hermes 需要一种 Hermuse 不支持的登录方式（{providers}）。',
  'Hermes {version} is not supported (needs {supported})':
      '不支持 Hermes {version}（需要 {supported}）',
  'Host unreachable: {url}': '无法访问主机：{url}',
  'Enter the dashboard username': '请输入控制台用户名',
  'Enter the dashboard password': '请输入控制台密码',
  'Enter the session token': '请输入会话令牌',
  'That Hermes is already registered': '该 Hermes 已注册',
  'Wrong session token.': '会话令牌不正确。',
  'Login rejected (401): check username and password': '登录被拒绝（401）：请检查用户名和密码',
  'Looking for Hermes at {address}…': '正在 {address} 查找 Hermes…',
  'Hermes {version} · paste its session token '
          '(HERMES_DASHBOARD_SESSION_TOKEN).':
      'Hermes {version} · 粘贴它的会话令牌（HERMES_DASHBOARD_SESSION_TOKEN）。',
  'Hermes {version} · sign in with your dashboard account.':
      'Hermes {version} · 用你的控制台账户登录。',
  'Web app: {url}': '网页应用：{url}',
  '{error}\n\nMake sure TCP ports 80 and 443 are reachable from the '
          'internet in both the server and provider firewalls.':
      '{error}\n\n请确认服务器和提供商两侧的防火墙都允许从互联网访问 '
      'TCP 80 和 443 端口。',

  // Full-page failures.
  'Secure storage unavailable': '安全存储不可用',
  'Hermuse keeps your Hermes credentials in the system keyring, which could '
          'not be reached. Nothing was stored in plain text.\n\n'
          'Unlock the system keyring, then restart Hermuse.\n\n{error}':
      'Hermuse 把你的 Hermes 凭据保存在系统密钥环中，但无法访问该密钥环。'
      '没有任何内容以明文保存。\n\n请解锁系统密钥环，然后重启 Hermuse。\n\n'
      '{error}',
  'Could not open the chat': '无法打开聊天',

  // Update prompt.
  'Hermuse Agent {version} available': '有可用的 Hermuse Agent {version}',
  'You run {current} on {platform}; {file} is ready.':
      '你正在 {platform} 上运行 {current}；{file} 已就绪。',
  'Skip this version': '跳过此版本',
  'Install it from the store listing.': '请从应用商店页面安装。',
  'Install it from the App Store listing.': '请从 App Store 页面安装。',
  'Install the newer .deb the same way (`sudo apt-get install ./file.deb`).':
      '用同样的方式安装新版 .deb（`sudo apt-get install ./file.deb`）。',
  'Replace the AppImage file with the newer one.': '用新版本替换这个 AppImage 文件。',
  'Open the .dmg and drag Hermuse Agent to Applications.':
      '打开 .dmg，把 Hermuse Agent 拖到「应用程序」。',
  'Run the Setup.exe; it installs for the current user.':
      '运行 Setup.exe，它会为当前用户安装。',
};
