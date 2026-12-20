'use strict';
// Nicknames intentionally identify shared saves, not authenticated accounts.
const SpectrumProfile = (() => {
  const rememberedKey='spectrum.profile.nickname', pendingKey='spectrum.profile.pending';
  const read=(key,fallback)=>{try{return JSON.parse(localStorage.getItem(key))??fallback}catch{return fallback}};
  const write=(key,value)=>{try{localStorage.setItem(key,JSON.stringify(value));return true}catch{return false}};
  let profile=null,busy=false,rpc,refreshUI,canOpen,queue=read(pendingKey,[]);
  if(!Array.isArray(queue))queue=[];
  queue=queue.filter(e=>e&&typeof e.name==='string'&&typeof e.id==='string');
  const el=id=>document.getElementById(id);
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
    el('profileSubmit').disabled=busy;
    el('profileClose').disabled=busy;
    el('shopButton').disabled=busy;
    el('closetButton').disabled=busy;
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
    if(!profile&&section!=='login')section='login';
    el('profileTitle').textContent=({login:'登记昵称',shop:'商城',closet:'更衣室'})[section];
    for(const key of ['login','shop','closet'])el('profile-'+key).hidden=key!==section;
    if(section==='login')el('nicknameInput').value=profile?.nickname??read(rememberedKey,'');
    status();if(!el('profileDialog').open)el('profileDialog').showModal();
    if(section!=='login')run(async()=>{await flush(profile.nickname);apply(await request(profile.nickname,'open'))});
  }
  function init(opts){
    rpc=opts.rpc;refreshUI=opts.refresh;canOpen=opts.canOpen;
    el('profileName').onclick=()=>show('login');
    el('shopButton').onclick=()=>show('shop');
    el('closetButton').onclick=()=>show('closet');
    el('profileClose').onclick=()=>el('profileDialog').close();
    el('profileDialog').addEventListener('cancel',e=>{if(busy)e.preventDefault()});
    el('profileForm').onsubmit=async e=>{
      e.preventDefault();const n=el('nicknameInput').value.trim();
      if(!n||n.length>24)return;
      if(await run(async()=>{apply(await request(n,'open'));write(rememberedKey,n);await flush(n)}))el('profileDialog').close();
    };
    for(const [id,action] of [['buySkin','buy'],['equipDefault','default'],['equipSkin','equip']])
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
  return {init,start,reward,show,get name(){return profile?.nickname??null},get equipped(){return !!profile?.boss_equipped}};
})();
