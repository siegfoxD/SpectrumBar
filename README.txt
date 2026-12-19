光谱酒吧 · 乱斗之夜 V0.2.1

【本地试玩】
1. 将整个 ZIP 解压至一个文件夹。
2. 双击 index.html，使用 Chrome 或 Edge 打开。
3. 选择模式、自己的角色和对手，点击开始对战。
4. 不需安装 Node.js、不需启动服务器、不需 GPT 账号或 API 密钥。

【键盘】
1P：A/D 旋转，W 推进，S 制动，J 攻击，K 技能，L 必杀（能量满后）。
2P：左/右 旋转，方向键上 推进，方向键下 制动，1 攻击，2 技能，3 必杀。
单人模式也可使用方向键替代 WASD。可点击屏幕操作键。
空格：暂停/继续。

【部署】
将解压后包含 index.html 的文件夹整体上传到支持静态网页的托管服务。
例如 Netlify Drop：https://app.netlify.com/drop
确保 index.html、style.css、game.js、dragon.webp、falcon.webp 位于同一级目录。
此项目为纯静态网页，不需要构建命令或服务端 API。若要求构建目录，选择包含 index.html 的目录。

【源码】
index.html：游戏界面
style.css：界面样式
game.js：战斗逻辑、角色配置、粒子特效、骰子判定
dragon.webp：伪龙炉心立绘
falcon.webp：游隼立绘
角色列表由 game.js 中的 configs 数组生成。
本包与当前 V0.2.1 网页游戏一致；不包含 Git 凭证或平台专用部署元数据。
