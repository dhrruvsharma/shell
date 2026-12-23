// Tests for the logic of services/Updates.qml, taken from the file itself and
// run with stand-ins for Quickshell's processes and timers.
//
//     node tests/updates-service.js
const fs=require("fs"),path=require("path"),U=fs.readFileSync(path.join(__dirname,"../services/Updates.qml"),"utf8");
const block=(s,i)=>{let j=s.indexOf("{",i),d=0,k=j;for(;;k++){if(s[k]=="{")d++;if(s[k]=="}"&&--d==0)break}return s.slice(j,k+1)};
const fnOf=(n,$)=>{const i=U.indexOf("function "+n+"(");return new Function("$",`with($){return (${U.slice(i,U.indexOf("{",i)).replace("function "+n,"function")+block(U,i)})}`)($)};
const handler=(id,$)=>{const i=U.indexOf("onStreamFinished: {",U.indexOf("id: "+id));return new Function("$",`with($){return function(text)${block(U,i+18)}}`)($)};
const statusExpr=U.match(/readonly property string status: ([\s\S]*?)\n    \/\/ Nothing/)[1];
let bad=0,n=0;const is=(name,a,b)=>{n++;const g=JSON.stringify(a)===JSON.stringify(b);if(!g)bad=1;console.log((g?"ok  ":"FAIL")+" "+name+(g?"":"  got "+JSON.stringify(a)+" want "+JSON.stringify(b)))};
function mk(){let clock=0;const r={probed:true,backend:"yay",get canUpgrade(){return this.probed&&!this.managed&&this.backend!==""&&this.backend!=="none"},managedBy:"",_again:false,get count(){return this.repoUpdates.length+this.aurUpdates.length},get repoChecked(){return this.repoStatus==="ok"||this.repoStatus==="none"},get managed(){return this.managedBy!==""},checking:false,_repoDone:true,_aurDone:true,lastChecked:0,repoStatus:"unknown",aurStatus:"unknown",repoError:"",aurError:"",repoUpdates:[],aurUpdates:[],upgrading:false,launchError:"",lastExitCode:-1,_sawRun:false,_launchedAt:0,refreshes:0,launched:0,
 repoProc:{set running(v){r.launchedRepo=true}},aurProc:{set running(v){}},launchProc:{set running(v){r.launched++}},Date:{now:()=>clock},Number,String,JSON,console};
 r.root=r;for(const f of["_read","_finish","refresh","updateAll"])r[f]=fnOf(f,r);const realRefresh=r.refresh;r.refresh=()=>{r.refreshes++;realRefresh()};
 r.status_=handler("statusProc",r);r.repo=handler("repoProc",r);r.aur=handler("aurProc",r);r.tick=ms=>clock+=ms;
 r.st=()=>new Function("root",`return ${statusExpr}`)(r);return r}
// checks
let r=mk();r.refresh();is("refresh starts both checks",r.checking,true);is("first check: checking",r.st(),"checking");
r.repo("linux 1 -> 2\n@@status ok\n");r.aur("@@status none\n");is("ok with one update",[r.st(),r.repoUpdates.length,r.aurUpdates.length,r.checking],["ok",1,0,false]);
r=mk();r.refresh();r.repo("@@status none\n");r.aur("@@status none\n");is("nothing pending: ok, zero",[r.st(),r.repoUpdates.length+r.aurUpdates.length],["ok",0]);
r=mk();r.refresh();r.repo("@@status failed\n@@error ==> ERROR: Cannot fetch updates\n");r.aur("foo 1 -> 2\n@@status ok\n");is("repo failed: failed, with why",[r.st(),r.repoError],["failed","==> ERROR: Cannot fetch updates"]);
r=mk();r.refresh();r.repo("@@status unavailable\n@@error checkupdates isn't installed\n");r.aur("@@status unavailable\n");is("no checkupdates: unavailable, not failed and not zero",r.st(),"unavailable");
r=mk();r.refresh();r.repo("a 1 -> 2\n@@status ok\n");r.aur("@@status failed\n@@error -> error fetching\n");is("AUR failed alone: partial, repo still listed, AUR error kept",[r.st(),r.repoUpdates.length,r.aurStatus,r.aurError],["partial",1,"failed","-> error fetching"]);
r=mk();r.refresh();r.repo("");r.aur("garbage\n");is("no status line at all: failed, never 'up to date'",[r.repoStatus,r.aurStatus],["failed","failed"]);
r=mk();r.managedBy="Omarchy";r.refresh();r.updateAll();is("Omarchy: nothing checked or launched",[r.checking,r.launched,r.st()],[false,0,"managed"]);
// following a run
const run=(seq,step=2000)=>{const r=mk();r.updateAll();for(const s of seq){r.tick(step);r.status_(s+"\n")}return r};
r=run(["idle","running","running","done 0"]);is("idle, running, done: over, refreshed, code 0",[r.upgrading,r.refreshes,r.lastExitCode],[false,1,0]);
r=mk();r.updateAll();r.updateAll();is("a second click while one runs: ignored",r.launched,1);
r=run(["idle","idle","idle","running","done 1"]);is("terminal slow to start: still waits",[r.upgrading,r.lastExitCode],[false,1]);
r=run(["done 0"]);is("over between two looks: still seen as over",[r.upgrading,r.refreshes],[false,1]);
r=run(["running","idle"]);is("killed (no result): over, refreshed",[r.upgrading,r.refreshes,r.lastExitCode],[false,1,-1]);
r=run(Array(15).fill("idle"),2500);is("never starts: gives up, says so",[r.upgrading,!!r.launchError,r.refreshes],[false,true,0]);
r=run(["idle","idle"]);is("still waiting a few seconds in",r.upgrading,true);
r=mk();r.status_("running\n");is("shell restarted during an upgrade: picks it up",r.upgrading,true);
r=mk();r.status_("done 0\n");is("past result at startup: nothing happens",[r.upgrading,r.refreshes],[false,0]);
// v2 regressions
r=mk();r.refresh();r.repo("@@status none\n");r.aur("@@status failed\n@@error failed to contact AUR\n");
is("repo none + AUR failed: partial, not ok",r.st(),"partial");
const can=(r)=>{const st=r.st();return r.canUpgrade&&!r.upgrading&&!(st==="ok"&&r.count===0)&&st!=="checking"};
is("and the upgrade stays possible",can(r),true);
r=mk();r.refresh();r.repo("@@status none\n");r.aur("@@status none\n");is("both none: up to date, upgrade not offered",[r.st(),can(r)],["ok",false]);
r=mk();r.refresh();r.refresh();is("refresh during a check: one more queued",r._again,true);
let starts=0;r.repoProc={set running(v){starts++}};r.repo("@@status none\n");r.aur("@@status none\n");is("and run once the first ends",[starts,r.checking],[1,true]);
r=mk();r.updateAll();r.refresh();r.tick(2000);r.status_("running\n");r.tick(2000);r.status_("done 0\n");is("upgrade ends mid-check: checked again after it",r._again,true);
r=mk();r.backend="none";r.updateAll();is("no backend: nothing launched, upgrade not offered",[r.launched,can(r)],[0,false]);
r=run(Array(12).fill("launching"),3000);is("'launching' (terminal still starting): keeps waiting past 30 s",r.upgrading,true);
r=run(Array(18).fill("idle"),2000);is("idle for 35 s after a launch: given up, says so",[r.upgrading,!!r.launchError],[false,true]);
r=mk();r.refresh();r.repo("@@status none\n");r.aur("foo 1 -> 2\nNothing to do\n@@status ok\n");is("ok with a malformed line: failed, says what",[r.aurStatus,r.aurUpdates.length,/unexpected output: Nothing to do/.test(r.aurError),r.st()],["failed",0,true,"partial"]);
r=mk();r.refresh();r.repo("@@status ok\n");r.aur("@@status none\n");is("ok with no updates at all: failed, not up to date",[r.repoStatus,r.st()],["failed","failed"]);
r=mk();r.refresh();r.repo("linux 1 -> 2\n@@status none\n");r.aur("@@status none\n");is("none, but with updates listed: failed",[r.repoStatus,r.count],["failed",0]);
r=mk();r.refresh();r.repo("@@status none\n@@status ok\n");r.aur("@@status none\n");is("two status lines: failed",r.repoStatus,"failed");
r=mk();r.refresh();r.repo("linux 1 -> 2 extra\n@@status ok\n");r.aur("@@status none\n");is("a record with extra words: failed",r.repoStatus,"failed");
r=mk();r.refresh();r.repo("@@status none\n");r.aur("bar 3 -> 4 [ignored]\n@@status ok\n");is("paru's [ignored] record: ok",[r.aurStatus,r.aurUpdates[0]&&r.aurUpdates[0].name],["ok","bar"]);
r=mk();r.status_("launching\n");is("restarted while launching: follows it",r.upgrading,true);
for(let i=0;i<5;i++){r.tick(2000);r.status_("launching\n")}r.tick(2000);r.status_("running\n");r.tick(2000);r.status_("done 0\n");is("then sees it run and finish, and checks again",[r.upgrading,r.refreshes,r.lastExitCode],[false,1,0]);
r=mk();r.status_("launching\n");for(let i=0;i<20;i++){r.tick(2000);r.status_("idle\n")}is("restarted while launching, and its token lapses: gives up, says so",[r.upgrading,!!r.launchError],[false,true]);
r=run(Array(40).fill("launching"),3000);is("long 'launching' (its question about the scope): keeps waiting",r.upgrading,true);
r=mk();r.refresh();r.repo("@@status none\n");r.aur("foo 1 -> 2\n@@status ok\n@@error failed to contact AUR\n");is("ok with an error: failed, not ok",[r.aurStatus,r.aurUpdates.length,r.aurError,r.st()],["failed",0,"failed to contact AUR","partial"]);
r=mk();r.refresh();r.repo("@@status none\n@@error something went wrong\n");r.aur("@@status none\n");is("none with an error: failed, not up to date",[r.repoStatus,r.repoError,r.st()],["failed","something went wrong","failed"]);
r=run(["running","launching","launching","running","done 0"]);is("running then launching: still following, then sees it finish",[r.upgrading,r.refreshes,r.lastExitCode],[false,1,0]);
r=run(["running","launching","launching"]);is("launching after running doesn't end it",[r.upgrading,r.refreshes],[true,0]);
console.log(n+" checks: "+(bad?"FAILURES":"all passed"));process.exit(bad)
