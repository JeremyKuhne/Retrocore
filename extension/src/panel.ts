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
#frontPanel .band{fill:#c9c6bd}
#frontPanel .socket{fill:#4a1216;stroke:#000;stroke-width:1.5}
#frontPanel .glow{fill:#ff4a36}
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
const paddles={blue:['#2b8fd6','#1c5f9c'],red:['#e02a3c','#9c1a2a'],metal:['#d9d9dc','#8f8f95']};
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
    for(const bar of layout.bands)panelNode('rect',{...bar,class:'band'},svg);
    for(const bar of layout.bars)panelNode('rect',{...bar,class:'bar'},svg);
    for(const text of layout.texts){
        const node=panelNode('text',{x:text.x,y:text.y,'font-size':text.size,'text-anchor':text.centered?'middle':'start','aria-hidden':'true',
            class:(text.bold?'bold ':'')+(text.dark?'dark':'')},svg);
        node.textContent=text.text;
    }
    for(const light of layout.lights){
        const group=panelNode('g',{'aria-hidden':'true'},svg);
        panelNode('title',{},group).textContent=light.name;
        panelNode('circle',{cx:light.x,cy:light.y,r:9,class:'socket'},group);
        const glow=panelNode('g',{opacity:0},group);
        panelNode('circle',{cx:light.x,cy:light.y,r:16,class:'glow',opacity:0.3},glow);
        panelNode('circle',{cx:light.x,cy:light.y,r:9,class:'glow'},glow);
        panelLights.push(glow);
    }
    const paddle=layout.style==='paddle';
    const half=paddle?46:40;
    const wide=paddle?58:52;
    for(const spec of layout.switches){
        const item={...spec,isUp:false};
        const toggle=spec.bit!==null;
        const group=panelNode('g',{class:'switch'+(toggle?' toggle':'')},svg);
        const [bright,dim]=paddles[spec.color]??paddles.metal;
        if(paddle){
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
            panelNode('circle',{cx:spec.x,cy:spec.y,r:17,fill:'#5c5c60',stroke:'#2a2a2c','stroke-width':3},group);
            const bat=panelNode('line',{x1:spec.x,y1:spec.y,x2:spec.x,stroke:bright,'stroke-width':15,'stroke-linecap':'round'},group);
            item.show=up=>bat.setAttribute('y2',spec.y+(up===undefined?0.1:up?-28:28));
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
