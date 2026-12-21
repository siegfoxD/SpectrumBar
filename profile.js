'use strict';
// Nicknames intentionally identify shared saves, not authenticated accounts.
const SpectrumProfile = (() => {
  const rememberedKey='spectrum.profile.nickname', pendingKey='spectrum.profile.pending';
  const read=(key,fallback)=>{try{return JSON.parse(localStorage.getItem(key))??fallback}catch{return fallback}};
  const write=(key,value)=>{try{localStorage.setItem(key,JSON.stringify(value));return true}catch{return false}};
  let profile=null,busy=false,rpc,refreshUI,canOpen,preview,restoreMusic,queue=read(pendingKey,[]);
  if(!Array.isArray(queue))queue=[];
  queue=queue.filter(e=>e&&typeof e.name==='string'&&typeof e.id==='string');
  const el=id=>document.getElementById(id);
  const freeTracks=[['default','阿卡狄亚休息室'],['beam','Apoplexy'],['slash','獰猛なる器'],['siren','海的女儿·续'],['buzz','RUMBLE'],['boss','一隅的魔王'],['tini','伏于夜空']];
  const status=(msg='')=>el('profileStatus').textContent=msg;
  function render(){
    el('profileName').textContent=profile?profile.nickname:'登记昵称';
    el('creditBalance').textContent=profile?String(profile.credits)+' 信用点':'— 信用点';
    el('profileBalance').textContent=el('creditBalance').textContent;
    el('buySkin').disabled=busy||!profile||profile.boss_owned||profile.credits<600;
    el('buySkin').textContent=profile?.boss_owned?'已购买':'购买 · 600 信用点';
    el('equipSkin').disabled=busy||!profile?.boss_owned||profile.boss_equipped;
    el('equipSkin').textContent=profile?.boss_equipped?'使用中':profile?.boss_owned?'穿戴':'未购买';
    el('equipDefault').disabled=busy||!profile||!profile.boss_equipped;
    el('equipDefault').textContent=profile?.boss_equipped?'穿戴':'使用中';
    const falconAvailable=typeof profile?.falcon_owned==='boolean';
    el('buyFalcon').disabled=busy||!falconAvailable||profile.falcon_owned||profile.credits<600;
    el('buyFalcon').textContent=profile?.falcon_owned?'已购买':falconAvailable?'购买 · 600 信用点':'暂未开放';
    el('falconEquip').disabled=busy||!profile?.falcon_owned||profile.falcon_equipped;
    el('falconEquip').textContent=profile?.falcon_equipped?'使用中':profile?.falcon_owned?'穿戴':'未购买';
    el('falconDefault').disabled=busy||!profile?.falcon_equipped;
    el('falconDefault').textContent=profile?.falcon_equipped?'穿戴':'使用中';
    el('profileSubmit').disabled=busy;
    el('profileClose').disabled=busy;
    el('shopButton').disabled=busy;
    el('closetButton').disabled=busy;el('playerButton').disabled=busy;el('gachaButton').disabled=busy;
    const available=typeof profile?.music_chariot==='boolean';
    for(const [id,key] of [['Chariot','chariot'],['Dathir','dathir'],['Scarlet','scarlet']]){
      const owned=profile?.['music_'+key],selected=profile?.music_choice===key,trackAvailable=typeof owned==='boolean';
      el('buy'+id).disabled=busy||!trackAvailable||owned||profile.credits<200;
      el('buy'+id).textContent=owned?'已购买':trackAvailable?'购买 · 200 信用点':'暂未开放';
      el('play'+id).disabled=busy||!owned||selected;
      el('play'+id).textContent=selected?'使用中':owned?'使用':'未购买';
    }
    el('musicAuto').disabled=busy||!available||!profile?.music_choice;
    el('musicAuto').textContent=profile?.music_choice?'使用':'使用中';
    const bossMusicAvailable=typeof profile?.boss_music_alt==='boolean';
    el('bossMusicDefault').disabled=busy||!bossMusicAvailable||!profile?.boss_music_alt;
    el('bossMusicDefault').textContent=profile?.boss_music_alt?'使用':'使用中';
    el('bossMusicAlt').disabled=busy||!bossMusicAvailable||!profile?.music_dathir||profile?.boss_music_alt;
    el('bossMusicAlt').textContent=profile?.boss_music_alt?'使用中':profile?.music_dathir?'使用':'未购买';
    for(const [id] of freeTracks){const b=el('useFree-'+id);if(b){const selected=profile?.music_choice===id;b.disabled=busy||!available||selected;b.textContent=selected?'使用中':'使用'}}
    refreshUI?.();
  }
  async function request(name,action,id=null){
    return rpc('spectrum_profile',{p_name:name,p_action:action,p_match_id:id});
  }
  function apply(p){if(!p||typeof p.nickname!=='string'||!Number.isSafeInteger(p.credits)||p.credits<0)throw Error('Invalid profile');profile=p;render()}
  async function flush(name){
    for(const entry of queue.filter(x=>x.name===name)){
      const p=await request(name,'reward',entry.id);
      queue=queue.filter(x=>x.id!==entry.id);write(pendingKey,queue);
      if(profile?.nickname===name)apply(p);
    }
  }
  async function run(task){
    if(busy)return false;busy=true;render();status('正在连接…');
    try{await task();status();return true}
    catch(e){console.warn('存档操作失败',e);status('存档连接或操作失败，请稍后重试。');return false}
    finally{busy=false;render()}
  }
  function show(section){
    if(!canOpen()||busy)return;
    if(!profile&&section!=='login'&&section!=='gacha')section='login';
    el('profileTitle').textContent=({login:'登记昵称',shop:'商城',closet:'更衣室',player:'唱片机',gacha:'头像扭蛋机'})[section];
    for(const key of ['login','shop','closet','player','gacha'])el('profile-'+key).hidden=key!==section;
    if(section==='login')el('nicknameInput').value=profile?.nickname??read(rememberedKey,'');
    status();if(!el('profileDialog').open)el('profileDialog').showModal();
    if(section!=='login'&&section!=='gacha')run(async()=>{await flush(profile.nickname);apply(await request(profile.nickname,'open'))});
  }
  function init(opts){
    rpc=opts.rpc;refreshUI=opts.refresh;canOpen=opts.canOpen;preview=opts.preview;restoreMusic=opts.restoreMusic;
    el('profileName').onclick=()=>show('login');
    el('shopButton').onclick=()=>show('shop');
    el('closetButton').onclick=()=>show('closet');
    el('playerButton').onclick=()=>show('player');el('gachaButton').onclick=()=>show('gacha');
    el('profileDialog').addEventListener('close',()=>restoreMusic?.());
    for(const [button,showMusic] of [['shopSkins',false],['shopMusic',true]])el(button).onclick=()=>{el('skinShop').hidden=showMusic;el('musicShop').hidden=!showMusic;el('shopSkins').classList.toggle('active',!showMusic);el('shopMusic').classList.toggle('active',showMusic);if(!showMusic)restoreMusic?.()};
    el('previewChariot').onclick=()=>preview?.('chariot');el('previewDathir').onclick=()=>preview?.('dathir');el('previewScarlet').onclick=()=>preview?.('scarlet');
    for(const [id,label] of freeTracks){const row=document.createElement('article'),title=document.createElement('b'),play=document.createElement('button'),use=document.createElement('button');title.textContent=label;play.type=use.type='button';play.textContent='试听';use.id='useFree-'+id;use.textContent='使用';play.onclick=()=>preview?.(id);use.onclick=()=>{if(profile&&canOpen())run(async()=>apply(await request(profile.nickname,'music_free_'+id)))};row.append(title,play,use);el('freeTracks').append(row)}

    el('profileClose').onclick=()=>el('profileDialog').close();
    el('profileDialog').addEventListener('cancel',e=>{if(busy)e.preventDefault()});
    el('profileForm').onsubmit=async e=>{
      e.preventDefault();const n=el('nicknameInput').value.trim();
      if(!n||n.length>24)return;
      if(await run(async()=>{apply(await request(n,'open'));write(rememberedKey,n);await flush(n)}))el('profileDialog').close();
    };
    for(const [id,action] of [['buyFalcon','buy_falcon'],['falconEquip','equip_falcon'],['falconDefault','default_falcon'],['buySkin','buy'],['equipDefault','default'],['equipSkin','equip'],['buyChariot','buy_chariot'],['buyDathir','buy_dathir'],['buyScarlet','buy_scarlet'],['playChariot','music_chariot'],['playDathir','music_dathir'],['playScarlet','music_scarlet'],['musicAuto','music_auto'],['bossMusicDefault','boss_music_default'],['bossMusicAlt','boss_music_alt']])
      el(id).onclick=()=>{if(profile&&canOpen())run(async()=>apply(await request(profile.nickname,action)))};
    render();
    const n=read(rememberedKey,'');
    if(typeof n==='string'&&n)run(async()=>{apply(await request(n,'open'));await flush(n)}).then(ok=>{if(!ok&&!profile)show('login')});
    else show('login');
  }
  function start(mode){if(mode==='auto')return true;if(profile&&!busy)return true;if(!busy)show('login');return false}
  async function reward(name,id,onStatus){
    if(!name||!id)return;
    if(!queue.some(x=>x.id===id)){queue.push({name,id});write(pendingKey,queue)}
    onStatus('信用点 · 正在结算…');
    try{
      // A single operation per round, idempotent on the server.
      const p=await request(name,'reward',id);
      queue=queue.filter(x=>x.id!==id);write(pendingKey,queue);
      if(profile?.nickname===name)apply(p);
      onStatus('+200 信用点');
    }catch(e){console.warn('信用点待同步',e);onStatus('200 信用点待同步 · 下次联网重试')}
  }
  return {init,start,reward,show,get name(){return profile?.nickname??null},get equipped(){return !!profile?.boss_equipped},get falconEquipped(){return !!profile?.falcon_equipped},get music(){return profile?.music_choice||''},get bossMusic(){return !!profile?.boss_music_alt&&!!profile?.music_dathir}};
})();

