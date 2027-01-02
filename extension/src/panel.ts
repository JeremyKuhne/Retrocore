// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

// The front panel of a machine that has one, the Altair 8800 or the IMSAI 8080, under the display. The debug host's
// retro/panel request says where its lights, switches and lettering are, and each retro/frame how bright the lights are.
// The script is a template string, as the display panel's is: a backslash escape meant for it must be written doubled.

/** A front panel's switch pushed on the display panel, for retro/panel. */
export interface PanelSwitchPress { switch: string; up: boolean }

/** The switch in a message from the display panel, by its id and which way it went, or undefined for another message. */
export function panelSwitch(input: unknown): PanelSwitchPress | undefined {
    if (typeof input !== "object" || input === null || !("panelSwitch" in input)) return undefined;
    const press = input.panelSwitch;
    if (typeof press !== "object" || press === null) return undefined;
    const { id, up } = press as Record<string, unknown>;
    return typeof id === "string" && /^[a-z0-9]{1,16}$/.test(id) && typeof up === "boolean" ? { switch: id, up } : undefined;
}

export const frontPanelStyle = `
#frontPanel{margin:10px auto 0;max-width:1100px}
#frontPanel svg{display:block;width:100%;max-height:45vh;border-radius:4px;user-select:none}
#frontPanel text{font-family:Helvetica,Arial,sans-serif;fill:#e6ddc8;dominant-baseline:central}
#frontPanel text.dark{fill:#26262a}
#frontPanel text.bold{font-weight:700}
#frontPanel .bar{fill:#e6ddc8}
#frontPanel .rim{fill:#0c0c0c}
#frontPanel .shade{fill:#000;opacity:.35}
#frontPanel .shadow{stroke:#000;opacity:.15;stroke-linecap:round}
#frontPanel .push{fill:transparent;cursor:pointer;outline:none}
#frontPanel .push:focus-visible{stroke:var(--vscode-focusBorder);stroke-width:4}
#frontPanel .paused .push{cursor:not-allowed}
#frontPanel .switch.toggle .push{cursor:pointer}
`;

export const frontPanelScript = `
// The front panel: its layout comes once for each machine, and each frame has its lights' levels and its switches.
const frontPanel=document.getElementById('frontPanel');
const frontPanelButton=document.getElementById('frontPanelButton');
let panelOf;
let panelAsked;
let panelLights=[];
let panelSwitches=[];
const paddles={blue:['#2b8fd6','#1c5f9c'],red:['#e02a3c','#9c1a2a']};
// Bats have bare metal ends, or colored caps: each is lit, its own color, and shaded.
const caps={red:['#ff8a84','#d3262b','#7d0d12'],green:['#8fe6c4','#1f9e78','#0b5a42'],white:['#ffffff','#dedcd6','#96938c'],yellow:['#fff0a0','#dcb62c','#8a6c0c']};
function panelGradients(svg){
    const defs=panelNode('defs',{},svg);
    const add=(name,id,attributes,stops)=>{
        const gradient=panelNode(name,{id:'panel-'+id,...attributes},defs);
        for(const [color,offset,opacity=1] of stops)panelNode('stop',{offset,'stop-color':color,'stop-opacity':opacity},gradient);
    };
    const round=(id,fx,fy,...stops)=>add('radialGradient',id,{fx,fy},stops);
    const down=(id,...stops)=>add('linearGradient',id,{x2:0,y2:1},stops);
    const across=(id,...stops)=>add('linearGradient',id,{},stops);
    round('unlit',0.45,0.62,['#b3202c',0],['#7c0d17',0.45],['#4a060c',0.85],['#250205',1]);
    round('lit',0.5,0.5,['#ffd9c4',0],['#ff6a4c',0.3],['#fb2f22',0.75],['#b8140f',1]);
    round('halo',0.5,0.5,['#ff3a28',0,0.62],['#ff3020',0.35,0.26],['#ff2a1a',1,0]);
    round('ring',0.4,0.35,['#111111',0],['#1a1a1a',0.72],['#8d8f8e',0.78],['#565857',0.9],['#2a2b2b',1]);
    round('hole',0.5,0.5,['#000000',0],['#0b0b0b',0.8],['#1c1c1c',1]);
    round('end-metal',0.36,0.32,['#ffffff',0],['#d9dddf',0.3],['#83888a',0.75],['#4b4f50',1]);
    across('side-metal',['#6f7274',0],['#f4f6f7',0.22],['#c3c7c9',0.42],['#5d6163',0.7],['#a5a9ab',1]);
    for(const [name,[light,color,dark]] of Object.entries(caps)){
        round('end-'+name,0.36,0.3,[light,0],[color,0.35],[dark,1]);
        across('side-'+name,[dark,0],[light,0.3],[color,0.5],[dark,1]);
    }
    down('sheen',['#000000',0,0.12],['#000000',0.5,0],['#ffffff',1,0.08]);
    down('metal',['#dcdcda',0],['#c3c3c1',0.12],['#b4b4b2',0.55],['#a2a2a0',1]);
    down('top',['#6db3ee',0],['#4b9be0',0.45],['#1f5fa0',1]);
    down('bottom',['#5aa9ea',0],['#3f8fd6',0.35],['#235f9c',1]);
    across('left',['#3c8ad0',0],['#3580c6',0.6],['#1b4f86',1]);
    across('right',['#1f5a96',0],['#3580c6',0.4],['#5aa6e6',1]);
    // Aluminum brushed from side to side.
    const brushed=panelNode('filter',{id:'panel-brushed',x:0,y:0,width:1,height:1},defs);
    panelNode('feTurbulence',{type:'fractalNoise',baseFrequency:'0.004 0.9',numOctaves:2,seed:8,result:'noise'},brushed);
    panelNode('feColorMatrix',{in:'noise',type:'matrix',values:'0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0.9 0 0 0 -0.32',result:'streaks'},brushed);
    const merge=panelNode('feMerge',{},brushed);
    for(const layer of ['SourceGraphic','streaks'])panelNode('feMergeNode',{in:layer},merge);
}
const panelPaint=id=>'url(#panel-'+id+')';
// Soft at its edge: each of four lines is wider and darkens it a little.
function panelShadow(x,y,width,parent){
    const lines=[0,1,2,3].map(index=>panelNode('line',{x1:x,y1:y,class:'shadow','stroke-width':width-4+index*2.5},parent));
    return (dx,dy)=>{for(const line of lines){line.setAttribute('x2',x+dx);line.setAttribute('y2',y+dy);}};
}
// The case's frame, four boards that are each cut at a slant where they meet the next, and its shade on the panel.
function panelFrame({width,height,frame},svg){
    const right=width-frame;
    const bottom=height-frame;
    panelNode('rect',{x:frame,y:frame,width:right-frame,height:bottom-frame,fill:panelPaint('sheen')},svg);
    panelNode('rect',{x:frame,y:frame,width:right-frame,height:12,class:'shade'},svg);
    panelNode('rect',{x:frame,y:frame,width:7,height:bottom-frame,class:'shade'},svg);
    const corners=[[0,0,frame,frame],[width,0,right,frame],[width,height,right,bottom],[0,height,frame,bottom]];
    ['top','right','bottom','left'].forEach((side,index)=>{
        const [x1,y1,x2,y2]=corners[index];
        const [x3,y3,x4,y4]=corners[(index+1)%4];
        panelNode('polygon',{points:[x1,y1,x3,y3,x4,y4,x2,y2].join(' '),fill:panelPaint(side)},svg);
    });
}
function panelNode(name,attributes,parent){
    const node=document.createElementNS('http://www.w3.org/2000/svg',name);
    for(const key of Object.keys(attributes))node.setAttribute(key,String(attributes[key]));
    if(parent)parent.appendChild(node);
    return node;
}
function pressPanel(item,up){
    // A switch that stays put goes the other way, wherever it is clicked.
    if(item.bit!==null)up=!item.isUp;
    else if((up?item.up:item.down)==='')return;
    else{
        item.show(up);
        setTimeout(()=>item.show(item.rest),150);
    }
    api.postMessage({panelSwitch:{id:item.id,up}});
}
function buildPanel(layout){
    panelLights=[];
    panelSwitches=[];
    const svg=panelNode('svg',{viewBox:'0 0 '+layout.width+' '+layout.height,role:'group','aria-label':layout.name+' front panel'});
    panelNode('rect',{width:layout.width,height:layout.height,fill:layout.background},svg);
    panelGradients(svg);
    if(layout.frame>0)panelFrame(layout,svg);
    for(const bar of layout.bands){
        panelNode('rect',{...bar,fill:panelPaint('metal'),filter:panelPaint('brushed')},svg);
        panelNode('path',{d:'M'+bar.x+' '+bar.y+'h'+bar.width+'m0 '+bar.height+'h-'+bar.width,stroke:'#0c0c0c','stroke-width':2},svg);
        panelNode('rect',{x:bar.x,y:bar.y+bar.height,width:bar.width,height:6,class:'shade'},svg);
    }
    const shadows=panelNode('g',{},svg);
    for(const bar of layout.bars)panelNode('rect',{...bar,class:'bar'},svg);
    for(const shape of layout.shapes)panelNode('path',{d:shape.path,...(shape.stroke===0?{fill:shape.color,'fill-rule':'evenodd'}:{fill:'none',stroke:shape.color,'stroke-width':shape.stroke})},svg);
    for(const text of layout.texts){
        // The last letter has the spacing after it too.
        const node=panelNode('text',{x:text.x+(text.centered?text.spacing/2:0),y:text.y,'letter-spacing':text.spacing,'font-size':text.size,'text-anchor':text.centered?'middle':'start','aria-hidden':'true',
            class:(text.bold?'bold ':'')+(text.dark?'dark':'')},svg);
        node.textContent=text.text;
    }
    const paddle=layout.style==='paddle';
    const size=paddle?9:12.5;
    for(const light of layout.lights){
        if(!paddle)panelShadow(light.x+2,light.y+4,21,shadows)(5,17);
        const group=panelNode('g',{'aria-hidden':'true'},svg);
        panelNode('title',{},group).textContent=light.name;
        panelNode('circle',{cx:light.x,cy:light.y+1.5,r:size+2.5,class:'rim'},group);
        panelNode('circle',{cx:light.x,cy:light.y,r:size,fill:panelPaint('unlit')},group);
        const glow=panelNode('g',{opacity:0},group);
        panelNode('circle',{cx:light.x,cy:light.y,r:size*3.4,fill:panelPaint('halo')},glow);
        panelNode('circle',{cx:light.x,cy:light.y,r:size,fill:panelPaint('lit')},glow);
        panelNode('ellipse',{cx:light.x-size*0.32,cy:light.y-size*0.4,rx:size*0.28,ry:size*0.19,fill:'#fff',opacity:0.44},group);
        panelLights.push(glow);
    }
    const half=paddle?46:40;
    const wide=paddle?58:52;
    for(const spec of layout.switches){
        const item={...spec,isUp:false};
        const toggle=spec.bit!==null;
        const group=panelNode('g',{class:'switch'+(toggle?' toggle':'')},svg);
        if(paddle){
            const [bright,dim]=paddles[spec.color]??paddles.blue;
            const upper=panelNode('rect',{x:spec.x-wide/2,y:spec.y-half,width:wide,height:half},group);
            const lower=panelNode('rect',{x:spec.x-wide/2,y:spec.y,width:wide,height:half},group);
            // Pushed one way, that end of the paddle goes in, and the other stands out in the light.
            item.show=up=>{
                upper.setAttribute('fill',up===true?bright:dim);
                lower.setAttribute('fill',up===true?dim:bright);
                upper.setAttribute('height',up===undefined?half*0.8:half);
                lower.setAttribute('y',up===undefined?spec.y-half*0.2:spec.y);
                lower.setAttribute('height',up===undefined?half*1.2:half);
            };
        }else{
            // A colored cap is thicker than the bare bat. One at its middle points straight out, seen from a little above.
            const cap=spec.color in caps?spec.color:'metal';
            const bat=cap==='metal'?9:12;
            const shadow=panelShadow(spec.x+2,spec.y+8,bat*1.5,shadows);
            panelNode('circle',{cx:spec.x,cy:spec.y,r:17.5,fill:panelPaint('ring')},group);
            panelNode('circle',{cx:spec.x,cy:spec.y,r:12,fill:panelPaint('hole')},group);
            const side=panelNode('path',{fill:panelPaint('side-'+cap)},group);
            const end=panelNode('circle',{cx:spec.x,r:bat,fill:panelPaint('end-'+cap)},group);
            item.show=up=>{
                const reach=up===undefined?-3:up?-24:24;
                const length=up===undefined?54:up?44:62;
                shadow(length*0.27,length);
                end.setAttribute('cy',spec.y+reach);
                side.setAttribute('d',up===undefined
                    ?'M'+(spec.x-bat*0.9)+' '+(spec.y+4)+'a'+bat*0.9+' '+bat*0.9+' 0 1 0 '+bat*1.8+' 0a'+bat*0.9+' '+bat*0.9+' 0 1 0 '+-bat*1.8+' 0'
                    :'M'+(spec.x-bat*0.62)+' '+spec.y+'L'+(spec.x-bat*0.95)+' '+(spec.y+reach)+'h'+bat*1.9+'L'+(spec.x+bat*0.62)+' '+spec.y+'Z');
            };
        }
        const push=(up,y,height,label)=>{
            const area=panelNode('rect',{x:spec.x-wide/2,y,width:wide,height,class:'push',tabindex:0,role:toggle?'switch':'button','aria-label':label},group);
            panelNode('title',{},area).textContent=label;
            // A click leaves the keyboard with the machine; a key leaves it with the switch.
            area.addEventListener('click',()=>{
                pressPanel(item,up);
                screen.focus();
            });
            area.addEventListener('keydown',event=>{
                if(event.key!=='Enter'&&event.key!==' ')return;
                event.preventDefault();
                pressPanel(item,up);
            });
            return area;
        };
        if(toggle)item.area=push(true,spec.y-half,half*2,'Switch '+spec.up);
        else{
            if(spec.up!=='')push(true,spec.y-half,half,spec.up);
            if(spec.down!=='')push(false,spec.y,half,spec.down);
        }
        // A power switch rests at on, where it springs back to.
        const rest=spec.rest===null?undefined:spec.rest;
        item.show(toggle?false:rest);
        item.rest=rest;
        panelSwitches.push(item);
    }
    frontPanel.replaceChildren(svg);
    return svg;
}
let panelSvg;
function showPanel(message){
    if(message.machine!==lastFrame?.machine)return;
    panelOf=message.machine;
    panelSvg=buildPanel(message.panelLayout);
    drawPanel(lastFrame);
    layout();
}
const panelHidden=()=>api.getState?.()?.frontPanelHidden===true;
// The levels are parts of the time that each light is on. The eye sees a light that is on a tenth of the time as far
// more than a tenth as bright, so the opacity is nearer the level's square root.
function drawPanel(frame){
    const has=Array.isArray(frame?.panel?.lights);
    const shown=has&&!panelHidden();
    const changed=frontPanel.hidden===shown;
    frontPanel.hidden=!shown;
    frontPanelButton.hidden=!has;
    frontPanelButton.setAttribute('aria-pressed',String(shown));
    if(!has){
        panelAsked=undefined;
        if(changed)layout();
        return;
    }
    if(panelOf!==frame.machine){
        if(panelAsked!==frame.machine){panelAsked=frame.machine;api.postMessage({command:'panelLayout'});}
        return;
    }
    panelAsked=undefined;
    if(!shown){if(changed)layout();return;}
    frame.panel.lights.forEach((level,index)=>panelLights[index]?.setAttribute('opacity',(level/255)**0.45));
    for(const item of panelSwitches){
        if(item.bit===null)continue;
        const up=(frame.panel.switches>>item.bit&1)===1;
        if(up===item.isUp&&item.area.getAttribute('aria-checked')!==null)continue;
        item.isUp=up;
        item.area.setAttribute('aria-checked',String(up));
        item.show(up);
    }
    // The debugger has the machine stopped, so the session refuses its spring-return switches, and says why.
    panelSvg.classList.toggle('paused',frame.running!==true);
    if(!off.hidden)darkenPanel();
    if(changed)layout();
}
// The machine is off, so its lights are.
function darkenPanel(){for(const light of panelLights)light.setAttribute('opacity',0);}
frontPanelButton.addEventListener('click',()=>{
    api.setState?.({...(api.getState?.()??{}),frontPanelHidden:!panelHidden()});
    if(lastFrame)drawPanel(lastFrame);
    screen.focus();
});
`;
