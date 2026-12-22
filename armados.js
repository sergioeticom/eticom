/* ETICOM · Armados de impresión digital.
   La lógica de cálculo es la de la herramienta entregada por Operaciones (Eticom_Armados_Sistemas.html), sin cambiar sus reglas.
   Se monta dentro de la sección "Armados" de index.html. Los suajes y sus cavidades al eje se leen de las listas
   Digital México, Digital MTY y Suajes Láser Digital que ya carga el sistema (window.eticomSuajesArmados).
   Por ahora el pedido vive en memoria y se guarda/abre como archivo JSON (como en la herramienta original). */
(function () {
const CSS = `
#armSec{padding-top:20px;padding-bottom:60px}
#armSec h1{font:400 clamp(28px,4vw,40px)/1.05 var(--disp);letter-spacing:.02em;margin:4px 0 12px}
#armSec h2{font:400 26px/1.1 var(--disp);letter-spacing:.03em;margin:4px 0 8px}
#armSec p{margin:6px 0 12px}
#armSec .arm-bar{padding:6px 0 10px;justify-content:flex-end}
#armSec [data-id=err]{color:#d62828;font-weight:700;margin:0}
#armSec.arm-hoja3>[data-id=err]{order:4;flex:0 0 100%}
#armSec .arm-carga{display:flex;flex-direction:column;align-items:center;gap:12px;padding:48px 20px;margin:12px 0;border:2px dashed #9aa3b2;border-radius:12px;text-align:center}
#armSec .arm-carga b{font-size:22px}
#armSec .arm-medidas{margin:4px 0 8px}
#armSec .arm-medidas table{width:100%}
#armSec .arm-medidas tr.sel td{background:#e8f6f5}
#armSec .arm-medidas tr.sel td:first-child{box-shadow:inset 4px 0 0 #3fa7a0}
#armSec .arm-medidas input[type=number]{width:64px}
#armSec .arm-medidas .arm-suaje{width:150px}
#armSec .detalle-individual{font-size:15px;margin:6px 0}
#armSec .arm-fila-btn{background:none;border:0;padding:4px 2px;text-align:left;cursor:pointer;font:inherit;color:inherit}
#armSec .arm-fila-btn small{display:block;opacity:.7}
#armSec .arm-res.ok{color:#117a3d;font-weight:700}
#armSec .arm-res.no{color:#d62828;font-weight:700}
#armSec .arm-res.pend{color:#8a6d00;font-weight:700}
#armSec .arm-revision{border-left:5px solid #c28a00;background:#fff8e1;padding:6px 12px;margin:4px 0;font-size:13px;border-radius:6px}
#armSec .arm-revision.con-error{border-color:#d62828;background:#fdecec}
#armSec .arm-revision ul{margin:4px 0 0;padding-left:18px}
#armSec .arm-revision p{margin:4px 0 0;font-weight:700}
#armSec .rv-error{color:#b00020}
#armSec .rv-descartada{color:#555}
#armSec .arm-propone{display:flex;flex-wrap:wrap;align-items:center;gap:6px 14px;padding:6px 10px;border-radius:8px;margin:4px 0;font-size:13px}
#armSec .arm-tabs{display:flex;gap:6px;flex-wrap:wrap;margin:16px 0 4px;padding-bottom:10px;border-bottom:1px solid var(--line)}
#armSec section{border:1px solid var(--line);border-radius:8px;padding:16px;margin:14px 0;background:var(--surface)}
#armSec .row{display:flex;gap:9px;align-items:center;flex-wrap:wrap}
#armSec .arm-kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));background:var(--dark);color:#fff;border-radius:8px;margin:6px 0 0}
#armSec .arm-kpis .k small{color:#c9ccd8}
#armSec .arm-kpis .k b{color:var(--orange)}
#armSec [data-id=head]>small{color:var(--muted);letter-spacing:.08em;font-weight:700}
#armSec article{overflow:auto;border:1px solid var(--line);border-radius:8px;margin:8px 0}
#armSec table{white-space:nowrap}
#armSec th{cursor:default}
#armSec tbody tr{cursor:default}
#armSec button:not(.tab):not(.arm-op){border:1px solid var(--line);border-radius:8px;padding:10px 16px;font:700 15px var(--sans);cursor:pointer;min-height:44px;background:var(--alt);color:var(--ink)}
#armSec button:not(.tab):not(.arm-op):hover{border-color:var(--orange)}
#armSec button.go{background:var(--orange);color:var(--deep);border-color:var(--orange)}
#armSec button.go:hover{filter:brightness(1.07)}
#armSec input[type=number]{width:85px}
#armSec textarea{width:100%}
#armSec label{display:inline-block;margin:5px;font-size:14px;color:var(--muted);font-weight:700}
#armSec label input:not([type=checkbox]){display:block;font-weight:400;color:var(--ink)}
#armSec details summary{font-weight:700;cursor:pointer}
#armSec .warn{background:light-dark(#fff6e3,#2b2618);border-left:4px solid var(--amber);padding:10px 14px;border-radius:4px;margin:10px 0}
#armSec .ok{background:light-dark(#e3f4e9,#1d3326);color:light-dark(#22703f,#7fd29b);border-radius:4px;padding:10px 14px;margin:8px 0}
#armSec .positive{color:light-dark(#22703f,#7fd29b)!important}
#armSec .negative{color:light-dark(#a82a2a,#f09a9a)!important}
#armSec .positive,#armSec .negative{font-weight:700;print-color-adjust:exact}
#armSec .order-excess,#armSec .alertcut{border-left:4px solid var(--err);background:light-dark(#fbe3e3,#3d1f1f);color:light-dark(#a82a2a,#f09a9a);padding:10px 14px;border-radius:4px;margin:10px 0;break-inside:avoid;print-color-adjust:exact}
#armSec .arm-opbar{display:flex;gap:6px;flex-wrap:wrap;margin:8px 0}
#armSec .arm-resumen{width:100%;border-collapse:collapse;font-size:14px}
#armSec .arm-resumen th,#armSec .arm-resumen td{text-align:left;padding:3px 10px 3px 0;border:0;background:none}
#armSec .arm-resumen th,#armSec .arm-resumen td{color:inherit!important;text-shadow:none}
#armSec .arm-resumen th{font-size:12px;font-weight:700}
#armSec .arm-resumen td b{font-size:15px}
#armSec .arm-resumen tr.fno td:first-child{color:inherit}
#armSec .arm-cambios{font-size:12px;margin-top:4px}
#armSec .arm-opcion-activa{border-radius:4px;padding:10px 14px;margin:10px 0;break-inside:avoid}
#armSec mark.extra-sku{background:#48ff29;color:#092908;padding:.12em .48em;border-radius:3px;font-weight:700;print-color-adjust:exact}
#armSec .diff{color:light-dark(#983e09,#f0c060)}
#armSec .layouts{min-width:730px}
#armSec .layouts thead th{background:var(--dark);color:#fff}
#armSec .layouts td{white-space:normal;border:1px solid #73879a;padding:6px 10px}
#armSec .layouts .file{font-weight:700;text-align:center;font-size:18px}
#armSec .arm-tiras{display:grid;gap:8px;margin:6px 0}
#armSec .arm-fams{display:flex;gap:6px;flex-wrap:wrap;margin:8px 0}
#armSec .arm-fams .tab small{opacity:.75;font-weight:400}
#armSec .arm-hojas{display:flex;align-items:center;justify-content:center;gap:10px;margin:2px 0;font-size:13px}
#armSec .arm-hojas .arm-sin{font-size:18px;font-weight:800;color:#d62828;text-transform:uppercase;letter-spacing:.03em}
#armSec .arm-hojas button{min-width:40px;font-size:16px;line-height:1;padding:4px 10px}
#armSec .armados-resumen{display:flex;flex-wrap:wrap;align-items:center;gap:6px 14px;padding:6px 12px}
#armSec .armados-resumen h2{margin:0;font-size:18px}
#armSec .armados-resumen p{margin:0;font-size:13px}
#armSec .arm-tira header{padding:4px 12px}
#armSec .arm-rail{padding:6px 12px}
#armSec .arm-eje{margin-bottom:4px}
#armSec .arm-eje b{font-size:17px}
#armSec .arm-des b{font-size:13px}
#armSec .arm-tira{border:1px solid var(--line);border-radius:10px;background:light-dark(#fff,#1b1e27);padding:0;overflow:hidden;break-inside:avoid;box-shadow:0 1px 3px rgba(0,0,0,.08)}
#armSec .arm-tira header{display:flex;flex-wrap:wrap;align-items:center;gap:6px 12px;padding:4px 12px;font-size:13px;border-bottom:1px solid var(--line)}
#armSec .arm-tira .num{font-family:var(--disp);letter-spacing:.06em;font-size:15px;color:var(--orange)}
#armSec .arm-tira .chip{background:var(--dark);color:#fff;border-radius:999px;padding:1px 9px;font-size:11px;letter-spacing:.05em;text-transform:uppercase;print-color-adjust:exact}
#armSec .arm-tira .arch{font-weight:700}
#armSec .arm-tira .met{color:var(--muted)}
#armSec .arm-tira .tot{margin-left:auto;color:var(--muted)}
#armSec .arm-rail{background:#1a1d26;padding:6px 12px;border-top:2px dashed #3c4152;border-bottom:2px dashed #3c4152;print-color-adjust:exact;-webkit-print-color-adjust:exact}
#armSec .arm-cels{display:flex;gap:6px;flex-wrap:nowrap;flex:1;min-width:0;overflow-x:auto;padding-bottom:6px}
#armSec .arm-cels .arm-cel{flex:0 0 calc((100% - (var(--col,12) - 1)*6px)/var(--col,12));min-width:84px;max-width:none}
#armSec .arm-cels .arm-cel b{-webkit-line-clamp:2;word-break:break-word}
#armSec .arm-eje{display:flex;align-items:center;gap:10px;color:#ff4d4d;margin:0 0 4px 34px;print-color-adjust:exact;-webkit-print-color-adjust:exact}
#armSec .arm-eje b{font-family:var(--disp);font-size:17px;letter-spacing:.2em;line-height:1}
#armSec .arm-eje i{font-style:normal;font-size:20px;line-height:1}
#armSec .arm-eje::before,#armSec .arm-eje::after{content:"";flex:1;border-top:2px solid #ff4d4d}
#armSec .arm-cuerpo{display:flex;gap:8px;align-items:stretch}
#armSec .arm-des{width:26px;flex:none;display:flex;flex-direction:column;align-items:center;justify-content:flex-start;gap:6px;color:#ff4d4d;print-color-adjust:exact;-webkit-print-color-adjust:exact}
#armSec .arm-des i{font-style:normal;font-size:20px;line-height:1}
#armSec .arm-des b{writing-mode:vertical-rl;transform:rotate(180deg);font-family:var(--disp);font-size:11px;letter-spacing:.08em;white-space:nowrap}
#armSec .arm-cel{min-height:0}
#armSec .arm-cel{flex:1 1 92px;min-width:84px;max-width:190px;background:var(--paper);color:var(--tinta);border-radius:12px;padding:4px 8px 5px;display:flex;flex-wrap:wrap;align-items:baseline;gap:0 8px;box-shadow:inset 0 0 0 1px rgba(0,0,0,.12),0 1px 2px rgba(0,0,0,.35);position:relative;print-color-adjust:exact;-webkit-print-color-adjust:exact}
#armSec .arm-cel .cav{font-size:10px;opacity:.7;letter-spacing:.08em;flex:0 0 100%}
#armSec .arm-cel .sku{position:absolute;top:5px;right:8px;font-size:11px;font-weight:700;background:rgba(255,255,255,.55);border-radius:6px;padding:0 5px}
#armSec .arm-cel b{flex:0 0 100%;font-size:12.5px;line-height:1.2;display:-webkit-box;-webkit-line-clamp:1;-webkit-box-orient:vertical;overflow:hidden}
#armSec .arm-cel .pz{font-size:12px;font-weight:700}
#armSec .arm-cel .ext{font-size:10.5px;font-weight:700;color:#0d4d0d;background:#48ff29;border-radius:4px;padding:0 5px;justify-self:start;print-color-adjust:exact}
#armSec .arm-cel .ext.menos{background:#ffb3b3;color:#7a1010}
#armSec .arm-edicion{display:flex;flex-wrap:wrap;align-items:center;gap:8px 12px;margin:8px 0;font-size:13px;color:var(--muted)}
#armSec .arm-edicion .order-excess{flex-basis:100%;margin:0}
#armSec .arm-nuevo{border:2px dashed var(--line);border-radius:10px;padding:12px;text-align:center;color:var(--muted);font-size:13px}
#armSec .arm-cel[data-id]{cursor:grab;user-select:none;-webkit-user-select:none;touch-action:none}
#armSec .arm-cel.arm-arrastrando{opacity:.35}
#armSec .arm-cel.arm-destino,#armSec .arm-rail.arm-destino{outline:3px solid #ff4d4d;outline-offset:2px}
#armSec .arm-fantasma{position:fixed;z-index:9999;pointer-events:none;opacity:.92;box-shadow:0 8px 20px rgba(0,0,0,.45);transform:rotate(-2deg);flex:none;max-width:none}
#armSec .arm-cel .mv{font-size:11px;margin-top:2px;max-width:100%;padding:1px 2px}
#armSec details.arm-detalle{margin:6px 0 10px}
#armSec details.arm-detalle summary{cursor:pointer;color:var(--muted);font-size:13px}
#armSec .block{break-inside:avoid;print-color-adjust:exact;-webkit-print-color-adjust:exact}
#armSec .block tr:first-child td{border-top:4px solid var(--surface)}
#armSec .layouts .block td{background-color:var(--paper);color:#10263b;print-color-adjust:exact;-webkit-print-color-adjust:exact}
#armSec .layouts .block .file{border-left:5px solid var(--tinta);text-align:center}
#armSec .layouts .block .tag{display:block;font-size:.65em;letter-spacing:.08em;margin-bottom:3px;font-weight:700}
#armSec .layouts .block tr:hover td{box-shadow:inset 0 0 0 1px var(--tinta)}
#armSec .cuts{max-height:50vh;overflow:auto}
#armSec .cuts th{position:sticky;top:0}
#armSec .cuts td{padding:6px}
#armSec dialog{padding:22px;width:min(730px,96%)}
#armSec #special,#armSec dialog[data-id=special]{width:min(860px,96%)}
#armSec td small{display:block;max-width:300px;font-size:11px;line-height:1.15;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#armSec td small.mal{white-space:normal}
/* Tablas compactas: renglones bajos para dar menos scroll */
#armSec table{font-size:13px;line-height:1.25}
#armSec th{padding:6px 8px}
#armSec td{padding:3px 8px;vertical-align:middle}
#armSec td button:not(.tab):not(.arm-op){min-height:28px;padding:2px 10px;font-size:13px;border-radius:6px}
#armSec td input,#armSec td select{min-height:28px;padding:2px 6px;font-size:13px}
#armSec td input[type=number]{width:60px}
#armSec .arm-suaje{width:120px}
#armSec .layouts td{padding:3px 8px}
#armSec .layouts .file{font-size:16px}
#armSec article{margin:6px 0}
#armSec section{padding:12px}
#armSec .mal{color:light-dark(#a82a2a,#f09a9a);font-weight:700}
.arm-sug{position:fixed;z-index:60;width:min(560px,94vw);max-height:320px;overflow:auto;background:var(--surface);color:var(--ink);border:1px solid var(--line);border-radius:8px;box-shadow:0 12px 36px rgba(0,0,0,.28)}
.arm-sug[hidden]{display:none}
.arm-sug .t{padding:8px 12px;color:var(--muted);font-size:13px;font-weight:700;border-bottom:1px solid var(--line)}
.arm-sug .arm-op{display:block;width:100%;text-align:left;border:0;border-top:1px solid var(--line);background:transparent;padding:8px 12px;font:14px/1.35 var(--sans);color:var(--ink);cursor:pointer;min-height:40px;white-space:normal}
.arm-sug .arm-op:hover{background:light-dark(#fdf0ea,#2a2420)}
.arm-sug .si{color:light-dark(#22703f,#7fd29b);font-weight:700}
.arm-sug .no{color:var(--muted)}
#armSec .titulo-armado,#armSec .titulo-individual{display:none}
#armSec.arm-hoja3{display:flex;flex-wrap:wrap;align-items:center;gap:4px 14px}
#armSec[hidden]{display:none}
#armSec.arm-hoja3>.ch,#armSec.arm-hoja3 .arm-kpis,#armSec.arm-hoja3 .armados-resumen h2,#armSec.arm-hoja3 .armados-resumen button,#armSec.arm-hoja3 .arm-edicion span,#armSec.arm-hoja3 .medida-configurada>p.ok,#armSec.arm-hoja3 .medida-configurada>p:not(.ok):not(.warn){display:none}
#armSec.arm-hoja3>[data-id=head]{order:1}
#armSec.arm-hoja3>.arm-tabs{order:2}
#armSec.arm-hoja3>.arm-bar{order:3;margin-left:auto}
#armSec.arm-hoja3>[data-id=view],#armSec.arm-hoja3>footer{order:4;flex:0 0 100%}
#armSec.arm-hoja3 .arm-bar button,#armSec.arm-hoja3 .arm-tabs .tab{padding:4px 10px;min-height:0;font-size:13px}
#armSec.arm-hoja3 .armados-resumen:not(:has(p)){display:none}
#armSec.arm-hoja3 .medida-configurada{display:flex;flex-wrap:wrap;align-items:center;gap:4px 12px}
#armSec.arm-hoja3 .medida-configurada>.arm-tiras,#armSec.arm-hoja3 .medida-configurada>details{flex:0 0 100%}
#armSec.arm-hoja3 .warn{padding:2px 8px;font-size:12px;margin:2px 0}
#armSec.arm-hoja3 .arm-opbar{margin:2px 0}
#armSec.arm-hoja3 .arm-opcion-activa{margin:4px 0;padding:6px 12px}
#armSec.arm-hoja3 .arm-fams{margin:4px 0}
#armSec.arm-hoja3 .ch h2{font-size:15px;margin:0}
#armSec.arm-hoja3 [data-id=head] h1{font-size:18px;margin:0}
#armSec.arm-hoja3 .arm-bar{margin:2px 0}
#armSec.arm-hoja3 .medida-configurada>h2:first-child,#armSec.arm-hoja3 .medida-configurada>h2:first-child+p{display:none}
#armSec.arm-hoja3 .medida-configurada{padding-top:6px;padding-bottom:6px}
#armSec.arm-hoja3 .medida-configurada>p{margin:2px 0}
@media(max-width:720px){#armSec section{padding:12px}}
@media print{
body.arm-imprimiendo>*:not(#armSec):not(header.top){display:none!important}
body.arm-imprimiendo{background:#fff;color:#000}
body.arm-imprimiendo header.top{padding:0 0 6px}
body.arm-imprimiendo header.top img{width:58mm!important}
body.arm-imprimiendo header.top .dots{display:none}
#armSec{max-width:none;padding:0}
#armSec .arm-bar,#armSec .arm-tabs,#armSec .arm-opbar,#armSec .arm-hojas,#armSec .arm-fams,#armSec .arm-edicion,#armSec .arm-nuevo,#armSec .arm-cel .mv,#armSec details,#armSec .edit,#armSec footer,#armSec button,#armSec .arm-kpis,#armSec .armados-resumen,#armSec .ch,#armSec .arm-medidas,#armSec .arm-propone,#armSec .arm-carga{display:none!important}
#armSec section{padding:5px;margin:3px}
#armSec article{overflow:visible}
#armSec th,#armSec td{padding:4px;font-size:10px}
#armSec tr{break-inside:avoid}
#armSec .layouts{min-width:0}
#armSec .layouts td{font-size:10px;padding:2px}
#armSec .layouts .file{font-size:12px}
#armSec .medida-configurada>h2:first-child,#armSec .medida-configurada>p,#armSec .medida-configurada>.detalle-individual{display:none}
#armSec .titulo-armado{display:table-row}
#armSec .titulo-armado th{background:#fff;color:#16364a;text-align:left;font-size:13pt}
#armSec .titulo-individual{display:block;break-after:avoid}
@page{size:letter landscape;margin:7mm}
#armSec [data-id=head] h1{font-size:16px;margin:0}
#armSec [data-id=head] small{font-size:10px}
#armSec .medida-configurada{padding:0;border:0;margin:0 0 4px;line-height:1.12;break-inside:auto}
#armSec .arm-tira{break-inside:avoid;margin:0 0 5px;-webkit-print-color-adjust:exact;print-color-adjust:exact}
#armSec .arm-tira *{-webkit-print-color-adjust:exact;print-color-adjust:exact}
#armSec .arm-tira header{padding:2px 8px}
#armSec .arm-rail{padding:3px 6px}
#armSec .arm-cel{min-height:0;padding:3px 6px}
#armSec .arm-tiras{gap:0}
#armSec .arm-cel{display:flex;flex-wrap:wrap;align-items:baseline;gap:0 6px}
#armSec .arm-cels{flex-wrap:wrap;overflow:visible;padding-bottom:0}
#armSec .arm-cel .cav{display:none}
#armSec .arm-cel b{flex:0 0 100%;font-size:8.5px;line-height:1.1;-webkit-line-clamp:1}
#armSec .arm-cel .pz,#armSec .arm-cel .ext,#armSec .arm-cel .sku{font-size:8px}
#armSec .arm-eje{margin:0;line-height:1;font-size:9px}
#armSec .arm-tira header{font-size:9px}
#armSec .arm-des{padding:0 2px}
#armSec .arm-des b{font-size:6px;letter-spacing:0;line-height:1}
#armSec .arm-des i{font-size:8px;line-height:1}
#armSec .medida-configurada .layouts tbody.block+tbody.block tr:first-child td{border-top:1.2pt solid #455968}
#armSec .medida-configurada h2+article{break-before:avoid-page}
#armSec .medida-configurada h2{font-size:14px;margin:4px 0;break-after:avoid}
#armSec .medida-configurada th,#armSec .medida-configurada td,#armSec .medida-configurada .layouts td{font-size:9px;line-height:1.1;padding:1px 3px}
#armSec .medida-configurada .layouts .file{font-size:10px}
#armSec .medida-configurada .layouts .block .tag{font-size:8px;margin:0}
#armSec .medida-configurada .block tr:first-child td{border-top-width:2px}
#armSec .medida-configurada .sin-diferencias{font-size:10px;margin:4px 0}
#armSec section.medida-configurada{outline:1.3pt solid #28485d;outline-offset:2px;border:0;border-radius:0}
#armSec .positive,#armSec .negative{-webkit-print-color-adjust:exact}
}
section.medida-configurada{}
`;
const HTML = `
<div class="bar arm-bar"><button type="button" onclick="ARM.nuevo()">Nuevo pedido</button><button type="button" onclick="ARM.print()">Imprimir / PDF</button><button type="button" class="go" onclick="ARM.save()">Guardar pedido</button></div>
<div data-id="head"></div>
<input type="file" data-id="file" accept=".docx,.json" hidden onchange="ARM.loadOrder()"><p data-id="err" role="alert"></p>
<div data-id="view"></div>
<div class="arm-sug" data-id="sug" hidden></div>
<dialog data-id="editor"><form data-id="form"><h2>Editar SKU</h2><div data-id="inputs"></div><p data-id="msg"></p><button class="go">Aplicar</button> <button type="button" onclick="ARM.cerrar('editor')">Cancelar</button></form></dialog>
`;
window.eticomArmados = {
  montar(host) {
    if (host.dataset.listo) return;
    host.dataset.listo = '1';
    if (!document.getElementById('armadosCss')) { const st = document.createElement('style'); st.id = 'armadosCss'; st.textContent = CSS; document.head.appendChild(st); }
    host.innerHTML = HTML;
    iniciar(host);
  }
};
function iniciar(R) {
// ETICOM | Armados de impresión digital. Versión para integración.
// Inicio vacío. Para probar: cargarEjemplo() en la consola.
// La persistencia se concentra en el adaptador de datos y la exportación JSON.

// DATOS FICTICIOS. Sustituir por datos de la API mediante el adaptador.
const DATOS_EJEMPLO = {
  versionEsquema:1,
  pedido:{cliente:"CLIENTE DEMOSTRACIÓN",folio:"DEMO-001"},
  skus:[
    {id:1,consecutivo:"DEMO-A",piezas:5000,producto:"PRODUCTO ALFA",cara:"FRENTE",anchoMm:60,altoMm:80,acabado:"LAMINADO MATE",suaje:"RECTANGULAR",material:"COUCHÉ",reduccionPermitida:0,descripcionOriginal:""},
    {id:2,consecutivo:"DEMO-B",piezas:5000,producto:"PRODUCTO BETA",cara:null,anchoMm:60,altoMm:80,acabado:"LAMINADO MATE",suaje:"RECTANGULAR",material:"COUCHÉ",reduccionPermitida:0,descripcionOriginal:""},
    {id:3,consecutivo:"DEMO-C",piezas:10000,producto:"PRODUCTO GAMMA",cara:null,anchoMm:60,altoMm:80,acabado:"LAMINADO MATE",suaje:"RECTANGULAR",material:"COUCHÉ",reduccionPermitida:0,descripcionOriginal:""},
    {id:4,consecutivo:"",piezas:4000,producto:"PRODUCTO DELTA",cara:null,anchoMm:50,altoMm:70,acabado:"SIN ACABADO",suaje:"RECTANGULAR",material:"COUCHÉ",reduccionPermitida:0,descripcionOriginal:""}
  ],
  configuraciones:[
    {anchoMm:60,altoMm:80,acabado:"LAMINADO MATE",suaje:"RECTANGULAR",material:"COUCHÉ",cavidades:4},
    {anchoMm:50,altoMm:70,acabado:"SIN ACABADO",suaje:"RECTANGULAR",material:"COUCHÉ",cavidades:3}
  ]
}
const $=id=>R.querySelector('[data-id="'+id+'"]'), E=s=>String(s??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;'), F=n=>n.toLocaleString('en-US'), norm=s=>String(s).trim().toUpperCase().replace(/\s+/g,' '),sum=a=>a.reduce((v,x)=>v+x.q,0)

// Normalización de campos del pedido
function standardFinish(value){
  const text=norm(value).replace(/^(?:TINTA BLANCA|BLANCO)\s*\+\s*(?=\S)/,'').replace(/\s*[.,;+:-]*\s*\bC[ÓO]DIGO\b.*$/,'').replace(/[.,;:\s]+$/,'')
  const key=text.normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/\b(?:BARINEZ|BARNIS|BARNICES)\b/g,'BARNIZ').replace(/\bMATTE\b/g,'MATE').replace(/\bREG\.?(?=\s|$)/g,'REGISTRO').replace(/\s+/g,' ').trim()
  if(/^SIN (?:ACABADOS?|LAMINADO)$/.test(key))return 'SIN ACABADO'
  const film=key.match(/^(?:PLASTIFICAD[OA]|LAMINAD[OA])(?: (BRILLANTE|MATE))?$/)
  if(film)return film[1]?'LAMINADO '+film[1]:'PLASTIFICADO'
  if(key==='BARNIZ BRILLANTE MATE A REGISTRO')return 'BARNIZ MATE A REGISTRO'
  const varnish=key.match(/^BARNIZ(?: (BRILLANTE|MATE))?(?: (?:A |AL )?REGISTRO)?$/)
  if(varnish)return 'BARNIZ'+(varnish[1]?' '+varnish[1]:'')+(key.endsWith('REGISTRO')?' A REGISTRO':'')
  return text||norm(value)
}
function describedFinish(text){
  const match=text.match(/\b(?:SIN (?:ACABADOS?|LAMINADO)|PLASTIFICAD[OA]|LAMINAD[OA]|BARNIZ|BARINEZ|BARNIS|BARNICES)\b[^"“”|]*/i)
  return match?standardFinish(match[0]):''
}
function clean(x){
x.code=norm(x.code??'')
for(let k of ['size','finish','die','stock','name','side']){if(typeof x[k]!=='string'||!x[k].trim())throw Error('Faltan datos de '+k);x[k]=norm(x[k])}
x.size=x.size.replace(/\s*MM$/,'').replace(/\s*[X×]\s*/,' × ')
if(/^\d+(?:[.,]\d+)? × \d+(?:[.,]\d+)?$/.test(x.size))x.size=x.size.split(' × ').map(v=>Number(v.replace(',','.'))).join(' × ')
if(x.size!=='POR REVISAR'&&(!/^\d+([.,]\d+)? × \d+([.,]\d+)?$/.test(x.size)||x.size.split(' × ').some(n=>Number(n.replace(',','.'))<=0)))throw Error('Revisa la medida de '+x.code)
x.stock=x.stock.replace(/\s*(?:·|A)?\s*\d+\s+TINTAS?$/,'').replace(/^COUCHE$/,'COUCHÉ')
x.finish=standardFinish(x.finish)
x.cut=permission(x);if(!Number.isSafeInteger(x.q)||x.q<=0)throw Error('Revisa la cantidad en piezas de '+x.code)
return x}
function labelFields(description,fallbackName='',explicitSide=''){
  const quotes=[...description.matchAll(/["“«]([^"“”«»]+)(?:["”»]|$)/g)]
  const last=quotes.at(-1)
  let title=(last?.[1]?.trim()||fallbackName).trim()
  let spec=last?description.slice(0,last.index):description,reparado=false
  if(last&&/^CODE\b/i.test(title)){const m=spec.match(/(?:MATE|BRILLANTE|TINTAS?|COUCH[EÉ]|BARNIZ\S*|U\.V\.?)\s+((?:ETQ\.?|ETIQUETA)\s.+)$/);if(m){title=m[1].trim();spec=spec.slice(0,spec.length-m[1].length).trim();reparado=true}}
  const marker=/\b(FRENTE|DORSO|REVERSO|CINTILLO|CONTRA)\b/
  const leading=title.match(/^(?:ETQ\.?\s+)?(FRENTE|DORSO|REVERSO|CINTILLO|CONTRA)\b\s*[-–—:]?\s*/)
  const side=leading?.[1]||title.match(marker)?.[1]||explicitSide.match(marker)?.[1]||spec.replace(/["“«][^"”»]*["”»]/g,' ').match(marker)?.[1]||pendingField
  return {spec,title,reparado,name:leading?title.slice(leading[0].length)||title:title,side:side==='CONTRA'?'DORSO':side}
}
// Importación de archivos Word DOCX sin librerías
async function xmlText(buf){
let v=new DataView(buf),u=i=>v.getUint16(i,true),l=i=>v.getUint32(i,true),dec=new TextDecoder(),i=buf.byteLength-22
while(i>=0&&l(i)!==0x06054b50)i--
if(i<0)throw Error('Archivo Word no válido')
let j=l(i+16)
for(let k=0;k<u(i+10);k++){
let len=u(j+28),name=dec.decode(buf.slice(j+46,j+46+len))
if(name==='word/document.xml'){
let p=l(j+42),start=p+30+u(p+26)+u(p+28),data=buf.slice(start,start+l(j+20))
if(l(j+24)>25000000)throw Error('Documento demasiado grande para abrir localmente')
if(u(j+10)===0)return dec.decode(data)
return await new Response(new Blob([data]).stream().pipeThrough(new DecompressionStream('deflate-raw'))).text()}
j+=46+len+u(j+30)+u(j+32)}
throw Error('No se encontró la tabla del Word')}
const pendingField='POR REVISAR'
function wordRows(table,revision){
  const aliases={q:['CANTIDAD','CANT','MILLARES','MILLAR','PIEZAS','PZAS'],unit:['PRESENTACION','UNIDAD','UNIDADES','U M','UM'],description:['DESCRIPCION','DESCRIPCION DEL PRODUCTO','CONCEPTO'],code:['CONSECUTIVO','SKU','CODIGO','CLAVE'],name:['PRODUCTO','NOMBRE','ARTICULO'],size:['MEDIDA','MEDIDAS','DIMENSIONES','MEDIDA MM'],finish:['ACABADO','ACABADOS'],die:['SUAJE','FORMA'],stock:['MATERIAL','SUSTRATO'],side:['FRENTE DORSO','CARA']}
  const label=value=>norm(value).normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/[^A-Z0-9]+/g,' ').trim()
  let columns=null,quantityHeader='',result=[],cont=0
  for(const row of table){
    const keys=row.map(label)
    const index=Object.fromEntries(Object.entries(aliases).map(([k,names])=>[k,keys.findIndex(h=>names.includes(h))]))
    if(index.q>=0 && (index.description>=0||index.name>=0||index.code>=0)){
      columns=index;quantityHeader=keys[index.q];continue
    }
    if(!columns||row.every(cell=>!cell.trim())||keys.some(h=>/^(SUBTOTAL|TOTAL)( GENERAL)?$/.test(h)))continue
    const get=k=>norm(row[columns[k]]||'')
    const d=get('description'), qty=get('q'), code=get('code')
    if(!qty&&!d&&!code&&!get('name'))continue
    const n=++cont,sinAcento=s=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'')
    const texto=(d||get('name')||code||row.join(' | ')).replace(/\s+/g,' ').slice(0,90)
    const rev=(estado,motivo)=>revision.push({partida:n,estado,motivo,texto})
    // Solo entran etiquetas. Lo demás (suajes, envíos, grabados, bolsas, cajas, rollos de empaque…) se descarta; lo que no se entiende se marca como error.
    const D=sinAcento(norm(d||get('name')||''))
    const noEtiqueta=D.match(/^(SUAJES?|ENVIOS?|FLETES?|HOT STAMPING|GRABADOS?|PLACAS?|CLICHES?|BOLSAS?|CAJAS?|ROLLOS?|BOBINAS?|EMPAQUES?|HERRAMENTALES?|DISENOS?|MAQUILA)\b/)
    if(noEtiqueta){rev('descartada','No es etiqueta ('+noEtiqueta[1].toLowerCase()+'): no entra a armados.');continue}
    if(!/\b(ETIQUETAS?|ETQ\.?)(?=\s|$)/.test(D)){rev('error','No dice que sea etiqueta: no pude interpretarla y no se arma.');continue}
    const unitOriginal=get('unit')||qty.replace(/[\d.,\s]/g,'')||quantityHeader,unit=sinAcento(unitOriginal)
    const juego=/JUEGOS?/.test(unit),piezas=/^(PZA|PZAS|PIEZA|PIEZAS)\.?$/.test(unit)
    const mult=juego?(/MILLAR|^MLS?\b/.test(unit)?1000:1):piezas?1:(/^(CANTIDAD|CANT|MILLAR(?:ES)?|MLS?)$/.test(unit)?1000:0)
    if(!mult){rev('error','No sé convertir la unidad «'+unitOriginal+'» a piezas (faltan datos, por ejemplo cuántas piezas trae cada rollo): no se arma.');continue}
    let number=qty.replace(/\s*(MILLARES?|MILLAR|MLS?|PZAS?\.?|PIEZAS?|JUEGOS?)$/,'').trim()
    if(mult===1&&/^\d{1,3}(,\d{3})+$/.test(number))number=number.replaceAll(',','')
    const q=Number(number.replace(',','.'))*mult
    if(!Number.isSafeInteger(q)||q<=0){rev('error','La cantidad «'+qty+'» no equivale a piezas enteras: no se arma.');continue}
    let run='',spec,name,side
    if(juego){
      // Millares de juegos: cada cavidad corre un juego completo (frente y dorso alternados). Solo se calcula el secuencial.
      if(/SECUENCIAL/.test(D))run='JUEGO SECUENCIAL'
      else{run='JUEGO JUNTO';rev('aviso','No dice «secuencial»: lo tomé como frente y dorso juntos (cada uno en su cavidad). Elige un suaje cuyas observaciones digan frente y dorso para confirmarlo.')}
      const titulos=[...d.matchAll(/["“«]([^"“”«»]+)["”»]/g)].map(m=>m[1].trim()).filter(s=>s&&!/^CODE\b/i.test(s))
      const qi=d.search(/["“«]/)
      spec=qi>=0?d.slice(0,qi):d
      name=(titulos[0]||get('name')||'').replace(/\s+(FET|FTE|FRENTE)\s*$/,'')
      side='FRENTE Y DORSO'
      if(titulos.length<2||titulos[0]===titulos[1])rev('aviso','Frente y dorso traen el mismo nombre (el dorso no tiene el suyo): revisa el pedido.')
    }else{
      const lf=labelFields(d,get('name'),get('side'));spec=lf.spec;name=lf.name;side=lf.side
      if(lf.reparado)rev('aviso','Faltaba una comilla en el nombre; lo leí como «'+lf.title+'».')
    }
    const measure=(get('size')||d).match(/(\d+(?:[.,]\d+)?\s*[X×]\s*\d+(?:[.,]\d+)?)\s*(MM\b|CM\b)?/)
    const material=spec.match(/\bIMPRES[AO]\s+EN\s+([^+]+?)\s*\+/)?.[1]||spec.match(/\bEN\s+(.+?)\s+(?:IMPRES[AO]\s+)?A\s+\d+\s+TINTAS?\b/)?.[1]||spec.match(/\b(COUCH[ÉE]|BOPP(?: BLANCO| TRANSPARENTE)?|POLIPROPILENO|POLIESTER|PAPEL KRAFT)\b/u)?.[1]
    const size=measure&&(measure[2]==='MM'||(get('size')&&!measure[2]))?measure[1]:pendingField
    const finishParts=spec.split('+').slice(1).map(v=>v.trim()).filter(v=>v&&!/^\d+\s*TINTAS?$/.test(v))
    const technicalText=d.replace(/["“][^"”]*["”]/g,' ')
    const embeddedCode=d.match(/\bCONSECUTIVO\s*:\s*([\w-]+(?:\s+\d+)?)\b/)?.[1]
    result.push({q,run,code:code||embeddedCode||'',size,stock:get('stock')||material||pendingField,die:get('die')||spec.match(/\b(RECTANGULAR|IRREGULAR|CIRCULAR|OVALADO|CUADRADO)\b/)?.[1]||pendingField,finish:get('finish')||finishParts.join(' + ').replace(/[. ]+$/,'').replace(/U\.V\.?/g,'UV')||describedFinish(technicalText)||pendingField,side,name:name||d||code||pendingField,source:row.join(' | '),partida:n})  }
  return result
}
function orderClient(lines){
  const nameLabel=/^(?:NOMBRE (?:DEL |DE )?CLIENTE|RAZ[ÓO]N SOCIAL|CLIENTE)\b\s*[:：-]?\s*/i
  const numberLabel=/^(?:NO\.?|N[ÚU]M(?:ERO)?\.?)\s*(?:DE\s+)?CLIENTE\b\s*:?\s*/i
  function name(value){
    const candidate=(value||'').trim()
    if(!/[a-záéíóúñ]/i.test(candidate)||/^(?:(?:FORMA|M[ÉE]TODO|CONDICIONES) DE PAGO|(?:\d+\s+)?(?:CHEQUE|TRANSFERENCIA|EFECTIVO)\b|NO\.|FOLIO\b|FECHA\b|RFC\b|DIRECCI[ÓO]N\b|PEDIDO\b)/i.test(candidate)||candidate.includes(':'))return ''
    return candidate
  }
  const headerEnd=lines.findIndex(line=>/^(?:AT['’]?N\b|CONDICIONES DE PAGO|CANTIDAD\b)/i.test(line))
  const header=headerEnd<0?lines:lines.slice(0,headerEnd)
  const address=/^(?:CALLE|AVENIDA|AV\.?|BLVD\.?|BOULEVARD|CARRETERA|CARR\.?|PRIVADA|PRIV\.?|CERRADA|CDA\.?|DOMICILIO)\s/i
  for(let i=1;i<header.length;i++){
    if(address.test(header[i])){
      const candidate=name(header[i-1].replace(nameLabel,''))
      if(candidate&&!candidate.includes('@'))return candidate
    }
  }
  const mail=header.findIndex(line=>/^(?:E-?)?MAIL\s+(?:DE\s+)?FACTURACI[ÓO]N/i.test(line))
  if(mail>=0){
    let i=mail+1
    while(i<header.length&&header[i].includes('@'))i++
    const candidate=name(header[i])
    if(candidate&&!address.test(candidate))return candidate
  }
  for(const label of [nameLabel,numberLabel]){
    for(let i=0;i<lines.length;i++){
      if(!label.test(lines[i]))continue
      const value=lines[i].replace(label,'')
      if(label===numberLabel&&value&&!/^\d/.test(value))continue
      const inline=name(label===numberLabel?value.replace(/^\d+\s*[-–]?\s*/,''):value)
      if(inline)return inline
      const j=i+1+(label===numberLabel&&!value&&/^\d+$/.test(lines[i+1]||'')?1:0)
      const next=name(lines[j])
      if(next)return next
    }
  }
  return ''
}
function readXML(str){
const revision=[];let doc=new DOMParser().parseFromString(str,'application/xml'),all=(o,n)=>Array.from(o.getElementsByTagNameNS('*',n)),txt=o=>all(o,'t').map(x=>x.textContent).join('')
let rows=all(doc,'tbl').flatMap(tbl=>wordRows(Array.from(tbl.children).filter(r=>r.localName==='tr').map(r=>Array.from(r.children).filter(c=>c.localName==='tc').map(c=>all(c,'p').map(txt).join(' ').trim())),revision)),ps=all(doc,'p').flatMap(p=>Array.from(p.getElementsByTagName('*')).map(n=>n.localName==='t'?n.textContent:['br','cr'].includes(n.localName)?'\n':'').join('').split(/\r?\n/)).map(s=>s.trim()).filter(Boolean),idx=ps.findIndex(s=>/NO\.?\s*PEDIDO/i.test(s))
{const vistos=new Set();for(const x of rows){const c=norm(x.code||'');if(!c)continue;if(vistos.has(c))revision.push({partida:x.partida,estado:'aviso',motivo:'El consecutivo «'+c+'» está repetido en dos partidas.',texto:String(x.name||'').slice(0,90)});vistos.add(c)}}
revision.sort((a,b)=>(a.partida||999)-(b.partida||999))
return {rows,revision,folio:idx<0?'':ps[idx].match(/\d+/)?.[0]||'',client:orderClient(ps),caps:{}}}
// Validación de las partidas antes de guardarlas.
function validate(a){let seen=new Set();a.forEach((x,i)=>{clean(x);x.id=i+1;seen.add(x.code)})}
// Almacenamiento en memoria. Sustituir estas funciones por llamadas a la API.
function emptyOrder(){return {client:'',folio:'',rows:[],caps:{},dies:{},revision:[]}}
function dimensiones(size){
  if(size===pendingField)return {anchoMm:null,altoMm:null}
  const [anchoMm,altoMm]=size.split(' × ').map(v=>Number(v.replace(',','.')))
  return {anchoMm,altoMm}
}
function medida(ancho,alto){
  return ancho==null||alto==null?pendingField:ancho+' × '+alto
}
function claveGrupo(x){const k=[x.size,x.finish,x.die,x.stock];if(x.run)k.push(x.run);return JSON.stringify(k)}
function normalizarPedido(o){
  const skus=o.rows.map(x=>({
    id:x.id, consecutivo:x.code, piezas:x.q, producto:x.name,
    cara:x.side===pendingField?null:x.side, ...dimensiones(x.size),
    acabado:x.finish, suaje:x.die, material:x.stock,
    reduccionPermitida:permission(x), tipoCorrida:x.run||null, descripcionOriginal:x.source||''
  }))
  const claves=[...new Set([...Object.keys(o.caps||{}),...Object.keys(o.dies||{})])]
  const configuraciones=claves.map(key=>{
    const [size,acabado,suaje,material,run]=JSON.parse(key)
    const die=(o.dies||{})[key]
    return {...dimensiones(size),acabado,suaje,material,tipoCorrida:run||null,cavidades:Number((o.caps||{})[key])||0,suajeLista:die?die.lista:null,suajeNumero:die?String(die.numero):null}
  })
  return {versionEsquema:1,pedido:{cliente:o.client,folio:o.folio},skus,configuraciones,limiteAjuste:[0,1,2].includes(o.limit)?o.limit:1,revision:o.revision||[]}
}
function desnormalizarPedido(data){
  if(data.versionEsquema!==1||!data.pedido||!Array.isArray(data.skus)||!Array.isArray(data.configuraciones))throw Error('Formato de pedido incompatible.')
  const rows=data.skus.map(x=>({
    id:x.id,code:x.consecutivo||'',q:x.piezas,name:x.producto,side:x.cara||pendingField,
    size:medida(x.anchoMm,x.altoMm),finish:x.acabado,die:x.suaje,stock:x.material,
    cut:x.reduccionPermitida||0,run:x.tipoCorrida||'',source:x.descripcionOriginal||''
  }))
  const caps=Object.fromEntries(data.configuraciones.map(x=>[
    claveGrupo({size:medida(x.anchoMm,x.altoMm),finish:x.acabado,die:x.suaje,stock:x.material,run:x.tipoCorrida||''}),x.cavidades
  ]))
  const dies=Object.fromEntries(data.configuraciones.filter(x=>x.suajeLista&&x.suajeNumero).map(x=>[
    claveGrupo({size:medida(x.anchoMm,x.altoMm),finish:x.acabado,die:x.suaje,stock:x.material,run:x.tipoCorrida||''}),{lista:x.suajeLista,numero:String(x.suajeNumero)}
  ]))
  return {client:String(data.pedido.cliente||''),folio:String(data.pedido.folio||''),rows,caps,dies,limit:data.limiteAjuste,manualRows:data.armadosManuales||[],revision:data.revision||[]}
}
let datosPedido=normalizarPedido(emptyOrder())
function leerPedido(){return desnormalizarPedido(datosPedido)}
function guardarRegistroPedido(o){datosPedido=normalizarPedido(o)}
function guardarPartidas(rows){
  validate(rows)
  const o=leerPedido()
  o.rows=rows
  guardarRegistroPedido(o)
}
function guardarCavidades(key,n){
  const o=leerPedido()
  o.caps[key]=n
  guardarRegistroPedido(o)
}
function guardarReducciones(cambios){
  const o=leerPedido()
  for(const x of o.rows)if(cambios.has(x.id))x.cut=cambios.get(x.id)
  guardarRegistroPedido(o)
}
function leerDatosExportacion(){
  const filas=[]
  for(const [key,st] of manual){const [size,acabado,suaje,material,run]=JSON.parse(key)
    st.forEach((s,i)=>s.parts.forEach(([skuId,k])=>filas.push({...dimensiones(size),acabado,suaje,material,tipoCorrida:run||null,armado:i+1,skuId,cavidades:k,piezasPorCavidad:s.t})))}
  return {...structuredClone(datosPedido),armadosManuales:filas}
}
function restaurarManual(filas){
  manual.clear()
  const por=new Map()
  for(const f of filas||[]){if(!f.piezasPorCavidad||!f.cavidades)continue
    const key=claveGrupo({size:medida(f.anchoMm,f.altoMm),finish:f.acabado,die:f.suaje,stock:f.material,run:f.tipoCorrida||''})
    if(!por.has(key))por.set(key,new Map())
    const g=por.get(key);if(!g.has(f.armado))g.set(f.armado,{t:f.piezasPorCavidad,parts:[]})
    g.get(f.armado).parts.push([f.skuId,f.cavidades])}
  for(const [key,g] of por)manual.set(key,[...g.entries()].sort((a,b)=>a[0]-b[0]).map(([,s])=>s))
  conservarManual=manual.size>0
}
async function leerArchivoPedido(f){
  if(/\.json$/i.test(f.name)){
    const content=JSON.parse(await f.text())
    return content.versionEsquema===1?desnormalizarPedido(content):content
  }
  return readXML(await xmlText(await f.arrayBuffer()))
}
// Carga opcional para pruebas de Sistemas desde la consola.
function cargarEjemplo(){replaceOrder(desnormalizarPedido(structuredClone(DATOS_EJEMPLO)))}

function clearOrder(){
  guardarRegistroPedido(emptyOrder())
  dirty=false
  limit=1
  reviewKey=null
  $('file').value=''
  $('err').textContent=''
  show(0)
}
function nuevo(){if(dirty&&!confirm('Hay cambios sin guardar. ¿Empezar un pedido nuevo?'))return;clearOrder()}
function replaceOrder(o){validate(o.rows);if(!o.rows.length&&!(o.revision&&o.revision.length))throw Error('No hay partidas para importar');o.revision=o.revision||[];if(dirty&&!confirm('¿Reemplazar el pedido actual y descartar cambios sin guardar?'))return;guardarRegistroPedido(o);restaurarManual(o.manualRows);dirty=false;limit=[0,1,2].includes(o.limit)?o.limit:1;reviewKey=null;show(0)}
async function loadOrder(){try{
const f=$('file').files[0]
if(!f)throw Error('Selecciona un archivo de pedido.')
const o=await leerArchivoPedido(f)
o.client=o.client||f.name.replace(/\.[^.]+$/,'')
o.folio=o.folio||'—'
o.caps=o.caps||{}
o.dies=o.dies||{}
replaceOrder(o);$('file').value=''}catch(e){$('err').textContent=e.message}}
function skuLabel(id,delta){
  return delta>0?'<mark class="extra-sku" title="+'+F(delta)+' piezas">'+id+'</mark>':id
}
function markAudit(row){
  const delta=Number(row[6].replaceAll(',',''))-Number(row[5].replaceAll(',',''))
  return [skuLabel(row[0],delta),...row.slice(1)]
}
function difference(d){return d===0?'0':'<b class="'+(d>0?'positive':'negative')+'">'+(d>0?'+':'−')+F(Math.abs(d))+'</b>'}
function permission(x){return [500,1000].includes(x.cut)&&x.cut<x.q?x.cut:0}
function sharedRows(){return groups.filter(g=>g.items.length>1).flatMap(g=>g.items)}
// Compare complete layouts in production order of priority.
// Motor de optimización de armados
function compareCosts(a,b){
  for(let i=0;i<a.length;i++)if(a[i]!==b[i])return a[i]-b[i]
  return 0
}
function layoutCost(t,parts){
  if(!t)return [parts.length,0,0,0,0,0,0]
  const deltas=parts.map(([sku,cavities])=>t*cavities-sku.q)
  const reduction=deltas.reduce((v,d)=>v+Math.max(0,-d),0)
  const extra=deltas.reduce((v,d)=>v+Math.max(0,d),0)
  return [0,reduction,t%1000===0?0:1,extra,deltas.filter(d=>d>0).length,1,parts.length===2?0:1]
}
function addCosts(a,b){return a.map((v,i)=>v+b[i])}
function solve(rows,n,allow,special=false){
// A compatible group can fit in one exact layout when every order
// uses a whole number of cavities at the same quantity per cavity.
if(rows.length && rows.length<=n){
  const piecesPerCavity=sum(rows)/n
  if(piecesPerCavity>0 && piecesPerCavity%1000===0){
    const parts=rows.map(sku=>[sku,sku.q/piecesPerCavity])
    if(parts.every(([,count])=>Number.isInteger(count) && count>=1)){
      return {plans:[{t:piecesPerCavity,parts}],cost:layoutCost(piecesPerCavity,parts),limited:false}
    }
  }
}
let max=x=>special?permission(x):0,kind=x=>x.q+':'+max(x),options=new Map()
for(const x of rows){
  const adjustments=x.q===500?[0,0.5,1,2,-0.5,-1]:[0,1,2,-0.5,-1]
  options.set(x.id,adjustments.filter(e=>e<=allow && e*1000<=x.q && e*1000>=-max(x) && x.q+e*1000>0))
}


let memo=new Map(),budget=500000,limited=false
function search(left){
if(!left.length)return {cost:[0,0,0,0,0,0,0],plans:[]}
let key=left.map(kind).join()
if(memo.has(key)){
let {items,result}=memo.get(key),map=new Map(items.map((x,i)=>[x.id,left[i]]))
return {cost:result.cost,plans:result.plans.map(p=>({t:p.t,parts:p.parts.map(([a,k])=>[map.get(a.id),k])}))}}
let [a,...rest]=left,best
function consider(t,parts,remain,ex,cut=0){
let sub=search(remain),cost=addCosts(sub.cost,layoutCost(t,parts))
if(!best||compareCosts(cost,best.cost)<0)best={cost,plans:[{t,parts},...sub.plans]}}
const solo=Math.ceil(a.q/n)
consider(solo*n<=2*a.q?solo:0,[[a,n]],rest,0)
for(let e of options.get(a.id))for(let k=1;k<n;k++){
if(--budget<0){limited=true;return best}
let t=(a.q+1000*e)/k;if(!Number.isInteger(t))continue
function fill(start,free,p,x,cut){
if(!free){let ids=new Set(p.map(z=>z[0].id));consider(t,p,rest.filter(b=>!ids.has(b.id)),x,cut);return}
let seen=new Set()
for(let j=start;j<rest.length;j++){
if(--budget<0){limited=true;return}
let b=rest[j];if(seen.has(kind(b)))continue;seen.add(kind(b))
for(let f of options.get(b.id)){let c=(b.q+1000*f)/t;if(Number.isInteger(c)&&c<=free)fill(j+1,free-c,[...p,[b,c]],x+Math.max(0,f),cut+Math.max(0,-f))}
}}
fill(0,n-k,[[a,k]],Math.max(0,e),Math.max(0,-e))}
memo.set(key,{items:left,result:best});return best}
let r=search([...rows].sort((a,b)=>b.q-a.q||max(b)-max(a)));return {...r,limited}}
let dirty=false,groups=[],page=0
function download(name,data,type){let link=document.createElement('a');link.href=URL.createObjectURL(new Blob([data],{type}));link.download=name;link.click();setTimeout(()=>URL.revokeObjectURL(link.href),30000)}
function save(){download('Eticom_'+leerPedido().folio+'.json',JSON.stringify(leerDatosExportacion(),null,2),'application/json');dirty=false}
// Renderizado HTML y gestión de la interfaz
function table(headers,rows){return '<article><table><thead><tr>'+headers.map(v=>'<th>'+E(v)+'</th>').join('')+'</tr></thead><tbody>'+rows.map(row=>'<tr>'+row.map(v=>'<td>'+v+'</td>').join('')+'</tr>').join('')+'</tbody></table></article>'}
function regroup(){
let m=new Map()
const o=leerPedido()
for(let x of o.rows){let key=claveGrupo(x);if(!m.has(key))m.set(key,{key,...x,items:[]});m.get(key).items.push(x)}
groups=[...m.values()].sort((a,b)=>a.size.localeCompare(b.size,'es',{numeric:true})||a.finish.localeCompare(b.finish))
for(let g of groups){if(g.items.length===1)g.items[0].cut=0;let n=Number(o.caps[g.key]);g.n=Number.isInteger(n)&&n>0&&n<=32?n:0;g.nReal=g.n;if(g.run==='JUEGO JUNTO')g.n=Math.floor(g.n/2)}}
function setCap(i,v){let n=Number(v);if(v&&(!Number.isInteger(n)||n<1||n>32)){alert('Usa entre 1 y 32 cavidades enteras.');show(2);return}
guardarCavidades(groups[i].key,n);dirty=true;show(2)}
function summary(){const o=leerPedido(),r=o.rows;$('head').innerHTML=(r.length||(o.revision||[]).length)?'<small>PEDIDO · '+E(o.folio)+' · '+F(sum(r.filter(x=>!x.run)))+' etiquetas'+(r.some(x=>x.run)?' + '+F(sum(r.filter(x=>x.run)))+' juegos (frente y dorso)':'')+' · '+r.length+' SKU · <a href="#" onclick="ARM.show(1);return false">ver / editar SKU</a></small><h1>'+E(o.client||'Pedido en blanco')+'</h1>':''}
function panelRevision(){
  const o=leerPedido(),rv=o.revision||[];if(!rv.length)return ''
  const c=e=>rv.filter(x=>x.estado===e).length,hayError=c('error')>0
  const ico={descartada:'⊘ Descartada',error:'✖ No se pudo interpretar',aviso:'⚠ Aviso'}
  const resumen=o.rows.length+' entran a armados · '+c('descartada')+' descartadas · '+c('error')+' con error · '+c('aviso')+' avisos'
  const lineas=rv.map(x=>'<li class="rv-'+x.estado+'"><b>'+(x.partida?'Partida '+x.partida+' · ':'')+ico[x.estado]+'</b> — '+E(x.motivo)+(x.texto?' <small>«'+E(x.texto)+'»</small>':'')+'</li>').join('')
  return '<section class="arm-revision'+(hayError?' con-error':'')+'"><b>Revisión del pedido:</b> '+resumen+'<ul>'+lineas+'</ul>'+(hayError?'<p>No se inventó ningún dato. Corrige esas partidas en el pedido y vuélvelo a cargar.</p>':'')+'</section>'
}
function vacio(){return '<div class="arm-carga"><b>Carga el pedido</b><span>Arrastra aquí el Word del pedido (.docx) o un pedido guardado (.json)</span><div class="row"><button type="button" class="go" onclick="ARM.elegirArchivo()">Elegir archivo</button><button type="button" onclick="ARM.edit(0)">Capturar a mano</button></div></div>'}
function show(p){
if(p===1)return detail(-1)
page=2;R.classList.add('arm-hoja3');regroup();if(reviewKey&&!groups.some(g=>g.key===reviewKey))reviewKey=null;summary()
if(!leerPedido().rows.length){$('view').innerHTML=panelRevision()||vacio();return}
plan()}
function detail(i){
page=1;R.querySelectorAll('[data-nav] button').forEach((b,j)=>b.setAttribute('aria-selected',String(j===1)))
let a=i<0?leerPedido().rows:groups[i].items
$('view').innerHTML='<section><div class="row"><h2>'+a.length+' SKU · '+F(sum(a))+' etiquetas</h2><button class="go" onclick="ARM.show(2)">← Volver a medidas</button><button onclick="ARM.edit(0)">Agregar SKU</button><button onclick="ARM.print()">Imprimir</button></div><p>Los números siguen el orden del pedido. Puedes consultar la descripción original al editar.</p>'+table(['#','Consecutivo','Millares','Producto','Descripción','Medida','Acabado','Suaje','Material',''],a.map(x=>[x.id,E(x.code||'—'),F(x.q/1000),E(x.name),E(x.side===pendingField?'—':x.side),E(x.size),E(x.finish),E(x.die),E(x.stock==='COUCHÉ'?'Couché':x.stock),'<button onclick="ARM.edit('+x.id+')">Editar</button>']))+'</section>'}
function edit(id){
let x=leerPedido().rows[id-1]||{},keys={code:'Consecutivo (opcional)',q:'Millares',name:'Producto',side:'Frente o dorso',size:'Medida en mm',finish:'Acabado',die:'Suaje / forma',stock:'Material'}
$('inputs').innerHTML=Object.entries(keys).map(([k,l])=>'<label>'+l+'<input '+(k==='code'?'':'required')+' name="'+k+'" '+(k==='q'?'type="number" min="0.001" step="0.001"':'')+' value="'+E(k==='q'?(x.q?x.q/1000:''):x[k])+'"></label>').join('')+'<p><small>'+E(x.source)+'</small></p>'+(id?'<button type="button" onclick="ARM.removeSku('+id+')">Quitar partida</button>':'')
$('msg').textContent='';$('editor').showModal()
$('form').onsubmit=e=>{e.preventDefault();try{let y={...x,...Object.fromEntries(new FormData(e.target))};y.q=Number(y.q)*1000;if(y.code!==x.code||y.q!==x.q)y.cut=0;let a=leerPedido().rows.slice();a[id?id-1:a.length]=y;guardarPartidas(a);dirty=true;$('editor').close();show(page)}catch(e){$('msg').textContent=e.message}}}
function removeSku(id){if(leerPedido().rows.length<2)return alert('Se requiere al menos una partida.');if(confirm('¿Quitar '+leerPedido().rows[id-1].code+' y renumerar los SKU?')){const rows=leerPedido().rows;rows.splice(id-1,1);guardarPartidas(rows);dirty=true;$('editor').close();show(page)}}
let limit=1,reviewKey=null
const palette=['ffe38a','9fcaf8','b8e59a','f6b2cd','a7e5e4','d4b7fa','ffaca1','cde78b','fac394','aabafa','80dbba','f6c6f0','d7c4a9','93ddf6','ffb970','bbd1cf','f9ecaf','aba7ec','9cd2a2','eb9eac','b8e8ff','e3e6a0','dfacde','a8becd']
function paletteGenerator(){
let used=new Set(),seed=0
return function(id){
let hex=palette[id-1]
while(!hex||used.has(hex)){
let i=seed++,h=i*137.508%360,l=[.78,.86,.73,.82][i%4],a=(1-l)*(.58+.09*(i%5))
hex=[0,8,4].map(n=>{let k=(n+h/30)%12;return Math.round(255*(l-a*Math.max(-1,Math.min(k-3,9-k,1)))).toString(16).padStart(2,'0')}).join('')
}
used.add(hex)
let ink=hex.match(/../g).map(v=>Math.round(parseInt(v,16)*.49).toString(16).padStart(2,'0')).join('')
return '--paper:#'+hex+';--tinta:#'+ink
}}
// Para casi no hacer scroll: una pestaña por familia (medida) y las tiras de armados se reparten en hojas con flechas.
const hojas=new Map()
let imprimiendoTodo=false
// Una hoja por grupo de armados que sí se pueden intercambiar entre sí (tienen etiquetas idénticas); los que no, van juntos en una hoja.
function hojasDeTiras(arr){
  const n=arr.length,pad=[...Array(n).keys()],raiz=i=>pad[i]===i?i:(pad[i]=raiz(pad[i]))
  const compat=(a,b)=>a.t===b.t&&a.parts.some(([x,k])=>b.parts.some(([y,m])=>k===m&&x.q===y.q))
  for(let i=0;i<n;i++)for(let j=i+1;j<n;j++)if(compat(arr[i].plan,arr[j].plan))pad[raiz(j)]=raiz(i)
  const por=new Map();arr.forEach((o,i)=>{const r=raiz(i);if(!por.has(r))por.set(r,[]);por.get(r).push(o)})
  const hojas=[],sueltos=[]
  for(const lista of por.values()){if(lista.length>1)hojas.push({lista,titulo:lista.length+' armados con etiquetas intercambiables'});else sueltos.push(lista[0])}
  if(sueltos.length)hojas.push({sin:true,lista:sueltos,titulo:sueltos.length+(sueltos.length===1?' armado':' armados')+' sin intercambio posible'})
  return hojas
}
function paginaTiras(g,gi,arr){
  if(imprimiendoTodo)return '<div class="arm-tiras">'+arr.map(o=>o.h).join('')+'</div>'
  const hs=hojasDeTiras(arr),total=hs.length,h=Math.min(hojas.get(g.key)||0,total-1);hojas.set(g.key,h)
  const nav=total>1?'<div class="arm-hojas"><button type="button" onclick="ARM.hoja('+gi+',-1)" '+(h?'':'disabled')+' aria-label="Hoja anterior">◄</button><span'+(hs[h].sin?' class="arm-sin"':'')+'>Hoja <b>'+(h+1)+'</b> de '+total+' · '+hs[h].titulo+'</span><button type="button" onclick="ARM.hoja('+gi+',1)" '+(h<total-1?'':'disabled')+' aria-label="Hoja siguiente">►</button></div>':''
  return nav+'<div class="arm-tiras">'+hs[h].lista.map(o=>o.h).join('')+'</div>'
}
function barraEdicion(g,gi,r){
  const aviso=avisoManual.get(g.key)||''
  avisoManual.delete(g.key)
  const av=aviso?'<div class="order-excess">'+E(aviso)+'</div>':''
  if(!manual.has(g.key))return av?'<div class="arm-edicion">'+av+'</div>':''
  return '<div class="arm-edicion"><button type="button" onclick="ARM.auto('+gi+')">Deshacer intercambios</button><span>Hay etiquetas intercambiadas. La producción no cambia.</span>'+av+'</div>'
}
function tiraArmado(id,file,parts,cells,t,g,cavs,colorSku,ed,gi,slotId){
  const solo=parts.length===1,pzas=cells.length?t*cavs:0
  const celdas=cells.map((a,j)=>{
    const k=parts.find(([s])=>s.id===a.id)[1],d=t*k-a.q
    const mover=ed&&ed.edit?'<select class="mv" aria-label="Cambiar con otro SKU" onchange="ARM.cambiar('+ed.gi+','+a.id+',this.value)"><option value="">Cambiar con…</option>'+ed.skus.filter(s=>s[3]!==ed.slot).map(s=>'<option value="'+s[0]+'">Armado '+s[2]+' · '+E(s[1])+'</option>').join('')+'</select>':''
    return '<div class="arm-cel" '+(ed?'data-gi="'+ed.gi+'" data-id="'+a.id+'" ':'')+'style="'+colorSku(a.id)+'" title="'+E(productDescription(a))+'"><span class="cav">'+(g.run==='JUEGO JUNTO'?'PAR '+(j+1)+' · FTE + DSO':'C'+(j+1))+'</span><span class="sku">#'+a.id+'</span><b>'+E(a.name)+'</b><span class="pz">'+F(t)+(g.run?' juegos':' pzas')+'</span>'+(d>0?'<span class="ext">+'+F(d)+' extra</span>':d<0?'<span class="ext menos">'+F(d)+'</span>':'')+mover+'</div>'
  }).join('')
  return '<section class="arm-tira"><header><span class="num">ARMADO '+id+'</span>'+(solo?'<span class="chip">Individual</span>':'')+'<span class="arch">'+E(file)+'</span><span class="met">'+printedMeters(g.size,t,g.run==='JUEGO SECUENCIAL')+' por cavidad</span><span class="tot">'+(g.run==='JUEGO JUNTO'?cavs+(cavs===1?' par F+D · ':' pares F+D · '):cavs+' cav. · ')+F(t)+(g.run?' juegos':' pzas')+' c/u · '+F(pzas)+' total</span></header><div class="arm-rail" data-gi="'+gi+'" data-slot="'+(slotId||0)+'"><div class="arm-eje"><i>◄</i><b>EJE</b><i>►</i></div><div class="arm-cuerpo"><div class="arm-des"><i>▲</i><b>DESARROLLO</b></div><div class="arm-cels" style="--col:'+Math.min(cells.length||1,12)+'">'+celdas+'</div></div></div></section>'
}
function reviewGroup(i){
  reviewKey=groups[i].key
  show(2)
}
function individualCandidate(items,n,cap,special){
  // Offer a second layout for large, unique quantities that divide exactly.
  const counts=new Map()
  for(const sku of items)counts.set(sku.q,(counts.get(sku.q)||0)+1)
  const sorted=items.map(sku=>sku.q).sort((a,b)=>a-b)
  const upperQuartile=sorted[Math.floor((sorted.length-1)*.75)]
  const solos=items.filter(sku=>sku.q>upperQuartile && counts.get(sku.q)===1 && sku.q%(n*1000)===0)
  if(!solos.length)return null
  const chosen=new Set(solos)
  const result=solve(items.filter(sku=>!chosen.has(sku)),n,cap,special)
  for(const sku of solos){
    const entry={t:sku.q/n,parts:[[sku,n]]}
    result.plans.push(entry)
    result.cost=addCosts(result.cost,layoutCost(entry.t,entry.parts))
  }
  return result
}
function productDescription(sku){
  if(!sku.side||sku.side===pendingField||sku.name.split(/[^A-Z0-9]+/).includes(sku.side))return sku.name
  return sku.side+' - '+sku.name
}
function printedMeters(size,piecesPerCavity,run){
  const lengthMm=Number(size.split(' × ')[1].replace(',','.'))
  return F((lengthMm+3)*piecesPerCavity*(run?2:1)/1000)+' m'
}
// Selección de armados y cálculo de excedentes
function groupDistribution(g,n){
let best,partial=false
for(let cap=0;cap<=limit;cap++){
let opt=solve(g.items,n,cap)
if(g.items.some(permission)){
let trial=solve(g.items,n,cap,true)
partial ||= trial.limited||opt.limited
if(compareCosts(trial.cost,opt.cost)<0)opt=trial
}
const individual=individualCandidate(g.items,n,cap,g.items.some(permission))
if(individual){
  partial ||= opt.limited || individual.limited
  if(compareCosts(individual.cost.slice(0,5),opt.cost.slice(0,5))<=0)opt=individual
}
partial ||= opt.limited
if(!best||compareCosts(opt.cost,best.cost)<=0)best=opt
}
return {...best,limited:partial}
}
function excessWarning(requested,extra){
  const allowed=Math.floor(requested/10)
  if(extra<=allowed)return ''
  return '<p class="order-excess" role="alert"><strong>Distribución excede del 10%</strong><br>'+F(extra)+' etiquetas extra · Máximo permitido para este pedido: '+F(allowed)+'.</p>'
}
// ---------- Opciones cuando el excedente pasa del 10% del pedido completo ----------
// Opción 1: armados con excedentes (el cálculo original).
// Opción 2: recalcular quitando cavidades de las medidas que más excedente generan, hasta no pasar del 10%.
// Opción 3: mantener todas las cavidades y sacar de los armados los SKU que más excedente generan; cada uno corre solo, uno tras otro.
// En las opciones 2 y 3 se busca primero el cambio que más excedente quita por cada metro impreso extra.
let modo=1,modoAuto=true,modoFirma='',cacheEval=new Map()
// Armados armados a mano: por medida se guarda en qué armado (número de lugar) va cada SKU. Las cavidades y las piezas por cavidad se calculan solas.
const manual=new Map(),ultimoPlan=new Map(),avisoManual=new Map()
let conservarManual=false
function distribucionManual(g,st){
  const por=new Map(g.items.map(x=>[x.id,x]))
  const plans=st.map((s,i)=>({t:s.t,cav:s.parts.reduce((a,[,k])=>a+k,0),slot:i+1,manual:true,parts:s.parts.map(([id,k])=>[por.get(id),k])}))
  if(plans.some(p=>p.parts.some(([x])=>!x)))return null
  return {plans,cost:[0,0,0,0,0,0,0],limited:false}
}
function gruposActivos(){return groups.filter(g=>g.n&&![g.size,g.die,g.finish,g.stock].includes(pendingField))}
function distribucionGrupo(g,n,solos){
  if(manual.has(g.key)){const d=distribucionManual(g,manual.get(g.key));if(d)return d}
  const resto=g.items.filter(x=>!solos.has(x.id)),aparte=g.items.filter(x=>solos.has(x.id))
  const r=resto.length?groupDistribution({...g,items:resto},n):{plans:[],cost:[0,0,0,0,0,0,0],limited:false}
  let plans=r.plans
  if(n<g.n)plans=plans.map(p=>{
    // Un armado de un solo SKU conserva todas las cavidades del suaje; solo se quitan en los armados con varios SKU.
    if(!p.t||p.parts.length!==1)return p
    const [x]=p.parts[0],t2=Math.ceil(x.q/g.n),e2=t2*g.n-x.q,e1=p.t*p.parts[0][1]-x.q
    return e2<=x.q&&e2<=e1?{t:t2,parts:[[x,g.n]],cav:g.n}:p
  })
  return {...r,plans:[...plans,...aparte.map(x=>({t:Math.ceil(x.q/n),parts:[[x,n]]}))]}
}
function evaluarGrupo(g,n,solos){
  const k=g.key+(manual.has(g.key)?JSON.stringify(manual.get(g.key)):'')+'|'+n+'|'+g.items.filter(x=>solos.has(x.id)).map(x=>x.id).join(',')
  if(cacheEval.has(k))return cacheEval.get(k)
  const alto=Number(String(g.size).split(' × ')[1]?.replace(',','.'))||0
  let res
  if(g.items.length===1){
    const x=g.items[0],t=Math.ceil(x.q/n),d=t*n-x.q
    res={plans:[{t,parts:[[x,n]]}],extra:d<=x.q?d:0,metros:(alto+3)*t*(g.run==='JUEGO SECUENCIAL'?2:1)/1000,armados:1,pendiente:d>x.q}
  }else{
    const r=distribucionGrupo(g,n,solos);let extra=0,metros=0,armados=0
    for(const {t,parts} of r.plans){if(!t)continue;armados++;metros+=(alto+3)*t*(g.run==='JUEGO SECUENCIAL'?2:1)/1000;for(const [x,c] of parts)extra+=Math.max(0,t*c-x.q)}
    res={plans:r.plans,extra,metros,armados,pendiente:r.plans.some(p=>!p.t)}
  }
  cacheEval.set(k,res);return res
}
function evaluarTodo(ns,solos){
  let extra=0,metros=0,armados=0
  for(const g of gruposActivos()){const e=evaluarGrupo(g,ns.get(g.key),solos);extra+=e.extra;metros+=e.metros;armados+=e.armados}
  return {extra,metros,armados}
}
function extraPorSku(plans){
  const m=new Map()
  for(const {t,parts} of plans){if(!t)continue;for(const [x,k] of parts)m.set(x.id,(m.get(x.id)||0)+Math.max(0,t*k-x.q))}
  return m
}
// La regla del 10% se aplica por familia: misma medida, acabado, suaje y material. Cada familia tiene su propio máximo.
function resolverAjuste(){
  const firma=JSON.stringify(datosPedido)
  if(firma!==modoFirma){modoFirma=firma;modo=1;modoAuto=true;cacheEval=new Map();if(!conservarManual)manual.clear();conservarManual=false}
  if(!modoAuto||manual.size)return calcAjuste()
  // Se propone sola la mejor opción: la 1 si todo queda dentro del 10%; si no, la que lo logre con menos metros.
  let primero=null;const ok=[]
  for(const m of [1,2,3]){modo=m;const a=calcAjuste();if(m===1){if(a.logra)return a;primero=a}else if(a.logra)ok.push([a,a.filas.reduce((s,f)=>s+f.fin.metros,0)])}
  if(ok.length){ok.sort((x,y)=>x[1]-y[1]);modo=ok[0][0].modo;return ok[0][0]}
  modo=1;return primero
}
function calcAjuste(){  const activos=gruposActivos(),vacio=new Set(),ns=new Map(activos.map(g=>[g.key,g.n])),solos=new Set()
  const filas=activos.map(g=>{
    const tot=sum(g.items),perm=Math.floor(tot/10),base=evaluarGrupo(g,g.n,vacio)
    if(modo===2&&g.items.length>1&&base.extra>perm){
      // Solo se quitan cavidades en armados con varios SKU; los de un solo SKU conservan todas las del suaje.
      let n=g.n,cur=base
      while(cur.extra>perm){
        let mejor=null
        for(let m=n-1;m>=1;m--){
          const e=evaluarGrupo(g,m,vacio)
          if(e.pendiente&&!cur.pendiente)continue
          const gan=cur.extra-e.extra;if(gan<=0)continue
          const costo=e.metros-cur.metros,punt=costo<=0?Infinity:gan/costo
          if(!mejor||punt>mejor.punt||(punt===mejor.punt&&gan>mejor.gan))mejor={m,e,punt,gan}
        }
        if(!mejor)break
        n=mejor.m;cur=mejor.e
      }
      ns.set(g.key,n)
    }
    if(modo===3&&g.items.length>1&&base.extra>perm){
      // Se mantienen todas las cavidades; se van sacando SKU del armado compartido (corren solos) hasta quedar dentro del 10%.
      let cur=base
      while(cur.extra>perm){
        const libres=g.items.filter(x=>!solos.has(x.id));if(libres.length<2)break
        let mejor=null
        for(const x of libres){
          if(Math.ceil(x.q/g.n)*g.n-x.q>x.q)continue
          const nuevo=new Set(solos);nuevo.add(x.id)
          const e=evaluarGrupo(g,g.n,nuevo),resto=cur.extra-e.extra,costo=e.metros-cur.metros
          if(!mejor||resto>mejor.resto||(resto===mejor.resto&&costo<mejor.costo))mejor={x,resto,costo,e}
        }
        if(!mejor)break
        solos.add(mejor.x.id);cur=mejor.e
        const resto2=g.items.filter(x=>!solos.has(x.id));if(resto2.length===1){solos.add(resto2[0].id);cur=evaluarGrupo(g,g.n,solos)}
      }
    }
    const n=ns.get(g.key),fin=evaluarGrupo(g,n,solos)
    return {g,tot,perm,base,fin,n,ok:fin.extra<=perm}
  })
  return {modo,filas,logra:filas.every(f=>f.ok),solos,ns,activos,n:g=>ns.has(g.key)?ns.get(g.key):g.n}
}
function tablaMedidas(aj,clave){
  const filaDe=new Map(aj.filas.map(f=>[f.g.key,f])),pct=(v,tot)=>(tot?v/tot*100:0).toFixed(1)+'%'
  const fila=(g,i)=>{
    const f=filaDe.get(g.key);let res
    if([g.size,g.die,g.finish,g.stock].includes(pendingField))res='<span class="arm-res no">Faltan datos del SKU</span>'
    else if(!g.nReal)res='<span class="arm-res pend">Escribe el suaje</span>'
    else if(!g.n)res='<span class="arm-res no">Frente y dorso juntos necesita 2 cavidades o más</span>'
    else if(f){
      const nota=aj.modo===2&&f.n<f.g.n?' · '+f.g.n+'→'+f.n+' cav.':aj.modo===3&&f.g.items.some(x=>aj.solos.has(x.id))?' · SKU solos: '+f.g.items.filter(x=>aj.solos.has(x.id)).map(x=>'#'+x.id).join(', '):''
      res='<span class="arm-res '+(f.ok?'ok':'no')+'">'+(f.ok?'✔ ':'✖ ')+pct(f.fin.extra,f.tot)+' extra</span> <small>'+f.fin.armados+(f.fin.armados===1?' armado · ':' armados · ')+F(Math.round(f.fin.metros))+' m'+nota+'</small>'
    }else res=''
    return '<tr class="'+(g.key===clave?'sel':'')+'"><td><button type="button" class="arm-fila-btn" onclick="ARM.reviewGroup('+i+')"><b>'+E(g.size)+' mm</b> · '+E(g.finish)+'<small>'+E(g.stock==='COUCHÉ'?'Couché':g.stock)+(g.run?' · '+E(g.run)+' (cada juego = frente + dorso)':'')+'</small></button></td><td>'+g.items.length+'</td><td>'+F(sum(g.items)/1000)+'</td><td>'+celdaSuaje(g,i)+'</td><td><input aria-label="Cavidades al eje, medida '+(i+1)+'" type="number" min="1" max="32" placeholder="—" value="'+(g.nReal||'')+'" onchange="ARM.setCap('+i+',this.value)"></td><td>'+res+'</td></tr>'
  }
  return '<section class="arm-medidas"><table><thead><tr><th>Medida · acabado</th><th>SKU</th><th>Millares</th><th>No. de suaje</th><th>Cav. al eje</th><th>Resultado (máx. 10% extra)</th></tr></thead><tbody>'+groups.map(fila).join('')+'</tbody></table></section>'
}
function selectorOpciones(aj){
  if(!aj.filas.some(f=>f.base.extra>f.perm))return ''
  const nombres={1:'Con excedentes',2:'Quitando cavidades',3:'Armados + SKU solos'}
  return '<div class="arm-propone '+(aj.logra?'ok':'order-excess')+'"><span>Con la Opción 1 hay medidas que pasan del 10%. '+(modoAuto?'Se propone':'Mostrando')+' la Opción '+aj.modo+'.'+(aj.logra?'':' Aun así hay medidas fuera del 10%.')+'</span><span class="arm-opbar">'+[1,2,3].map(m=>'<button class="tab" type="button" aria-selected="'+(aj.modo===m)+'" onclick="ARM.modo('+m+')">'+m+' · '+nombres[m]+'</button>').join('')+'</span></div>'
}
function plan(){
const ajuste=resolverAjuste()
const colorFor=paletteGenerator(),colorSkuGen=paletteGenerator(),coloresSku=new Map(),colorSku=id=>{if(!coloresSku.has(id))coloresSku.set(id,colorSkuGen(id));return coloresSku.get(id)}
const clave=imprimiendoTodo?null:(reviewKey||(groups.find(g=>g.n&&g.items.length>1)||groups.find(g=>g.n)||groups[0]).key),tirasArr=[]
let orderExtra=0
let html='',direct=0,rounding=0,no=0,produced=0,over=0,reduced=0,pending=0
for(let [index,g] of groups.entries()){
let n=ajuste.n(g)
let distribution
if(n && ![g.size,g.die,g.finish,g.stock].includes(pendingField)){
  if(g.items.length===1){
    const q=g.items[0].q, delta=Math.ceil(q/n)*n-q
    if(delta<=q)orderExtra+=delta
  }else{
    distribution=distribucionGrupo(g,n,ajuste.solos)
    for(const {t,parts} of distribution.plans)
      for(const [sku,k] of parts)orderExtra+=Math.max(0,t*k-sku.q)
  }
}
if(clave && g.key!==clave)continue
const tituloImpreso=E(g.size)+' mm · '+n+(n===1?' cavidad':' cavidades')+' al eje'
html+='<section class="'+(n?'medida-configurada':'')+'"><h2>'+[g.size+' mm',g.finish,g.die,g.run].filter(Boolean).map(E).join(' · ')+'</h2><p>'+E(g.stock==='COUCHÉ'?'Couché':g.stock)+' · '+g.items.length+' SKU · '+F(sum(g.items))+' etiquetas</p>'+(n?'<h2 class="titulo-individual">'+tituloImpreso+'</h2>':'')
if([g.size,g.die,g.finish,g.stock].includes(pendingField)){pending+=sum(g.items);html+='<div class="warn">Completa los datos por revisar en «ver / editar SKU» para calcular esta medida.</div></section>';continue}
if(!n){pending+=sum(g.items);html+='<div class="warn">Escribe el número de suaje (o las cavidades al eje) en la fila de esta medida para calcularla.</div></section>';continue}
if(g.items.length===1){
let x=g.items[0],each=Math.ceil(x.q/n),total=each*n,delta=total-x.q
if(delta>x.q){pending+=x.q;html+='<p class="warn">SKU '+x.id+' pendiente. Con estas cavidades, el mínimo supera el 100 % extra permitido.</p></section>';continue}
direct++;rounding+=delta;produced+=total
html+='<h2 class="detalle-individual">Armado individual · SKU '+skuLabel(x.id,delta)+' · '+E(x.code||'—')+'</h2><p>'+E(productDescription(x))+'</p><p class="ok">Repetir el mismo arte en '+n+' '+(n===1?'cavidad':'cavidades')+' · <b>'+F(each)+' piezas por cavidad</b></p>'+table(['Descripción','Metros impresos lineales por cavidad','Pedido','Al eje','Pzas. / cavidad','Impresión total','Redondeo','A entregar'],[[E(x.name),printedMeters(g.size,each,g.run==='JUEGO SECUENCIAL'),F(x.q),n,F(each),F(total),difference(delta),F(x.q)]])+'<p>'+F(x.q)+' ÷ '+n+' = '+F(x.q/n)+(delta?' (redondeo hacia arriba)':'')+'. '+(delta?'Separar '+F(delta)+(delta===1?' etiqueta adicional':' etiquetas adicionales')+' para entregar el pedido exacto.':'La cantidad del armado coincide con el pedido.')+'</p></section>'
continue
}
const r=distribution;ultimoPlan.set(g.key,r.plans)
function stats(p){let count=0,ex=0,less=0,missing=0,one=0,two=0,seen=new Set()
for(let {t,parts,cav} of p.plans){
const cv=cav||n
if(t){count++;if(parts.reduce((a,v)=>a+v[1],0)!==cv)throw Error('Cavidades incompletas')}
for(let [x,k] of parts){
if(seen.has(x.id))throw Error('SKU en dos armados')
seen.add(x.id)
if(!t){missing++;continue}
let d=t*k-x.q
const valid=parts.length===1?t===Math.ceil(x.q/cv):(x.q===500&&d===500||[-1000,-500,0,1000,2000].includes(d))&&d>=-permission(x)
if(!valid||d>x.q||t<=0)throw Error('Cantidad fuera de tolerancia')
less+=Math.max(0,-d);ex+=Math.max(0,d);if(d===1000)one++;if(d===2000)two++
}}
if(seen.size!==g.items.length)throw Error('Faltan SKU')
return [count,one,two,difference(ex),difference(-less),missing,p.limited?'Parcial':'Completa']}
if(!manual.has(g.key))stats(r)
let audit=[],body='',tiras='',qty=0,minus=0,plus=0,ct=0,groupRounding=0
for(let {t,parts,cav,slot} of r.plans){
let cells=[],id=t?++no:'Pendiente'
if(t)ct++
let file=g.size.replace(' × ','X')+'-'+ct
for(let [a,k] of parts){let prod=t*k;qty+=prod;if(parts.length===1&&t)groupRounding+=prod-a.q;plus+=Math.max(0,prod-a.q);if(!t)pending+=a.q;else minus+=Math.max(0,a.q-prod)
cells.push(...Array(k).fill(a));audit.push([a.id,E(a.code||'—'),E(a.name),t?E(file):id,k,F(a.q),F(prod),t?difference(prod-a.q):'Pendiente'])}
if(!t)continue
tirasArr.push({plan:{t,parts},h:tiraArmado(id,file,parts,cells,t,g,cav||n,colorSku,{gi:index,slot:ct,edit:false,skus:[]},index,ct)})
body+='<tbody class="block" style="'+colorFor(id)+'">'+cells.map((a,j)=>'<tr><td>'+skuLabel(a.id,t*parts.find(([sku])=>sku.id===a.id)[1]-a.q)+'</td><td>'+(j+1)+'</td>'+'<td>'+E(a.code||'—')+'</td>'+(j?'':'<td class="file" rowspan="'+(cav||n)+'"><span class="tag">ARMADO '+id+(parts.length===1?' · INDIVIDUAL':'')+'</span>'+E(file)+'</td>')+'<td>'+E(productDescription(a))+'</td><td>'+printedMeters(g.size,t,g.run==='JUEGO SECUENCIAL')+'</td><td><b>'+F(t)+'</b></td></tr>').join('')+'</tbody>'}
produced+=qty;over+=plus-groupRounding;rounding+=groupRounding;reduced+=minus
if(g.items.some(permission))html+='<p>Reducciones permitidas por SKU · '+g.items.filter(permission).map(x=>'#'+x.id+' hasta '+difference(-permission(x))).join(' · ')+'</p>' 
html+='<p class="ok">'+ct+(ct===1?' armado · ':' armados · ')+F(qty)+' piezas · '+difference(plus)+' adicionales · '+difference(-minus)+' en reducciones</p>'
const raised=audit.filter(row=>Number(row[6].replaceAll(',',''))>Number(row[5].replaceAll(',',''))).sort((a,b)=>a[0]-b[0])
if(raised.length)html+='<p>SKU con aumento · '+raised.map(row=>markAudit(row)[0]).join(', ')+'</p>'
if(r.limited)html+='<p class="warn">Búsqueda parcial. Se muestra la mejor distribución encontrada dentro del tiempo de cálculo.</p>'
html+=''+barraEdicion(g,index,r)+paginaTiras(g,index,tirasArr)+'<details class="arm-detalle"><summary>Ver detalle (tabla)</summary><article><table class="layouts"><thead><tr><th># SKU</th><th>Cavidad al eje</th>'+'<th>Consecutivo</th><th>Nombre del archivo</th><th>Descripción</th><th style="white-space:normal">Metros impresos lineales por cavidad</th><th>Pzas. / cavidad</th></tr></thead>'+body+'</table></article></details>'
let diff=audit.filter(a=>a[7]!=='0'),heads=['#','Consecutivo','Producto','Archivo','Cavidades','Pedido','Producción','Diferencia']
html+='<details class="arm-detalle"><summary>Diferencias y verificación'+(diff.length?' · '+diff.length+' con diferencia':' · 0 piezas')+'</summary>'+(diff.length?'<h2>Diferencias · piezas</h2>'+table(heads,diff.map(markAudit)):'')+'<h3>Todos los SKU</h3>'+table(heads,audit.sort((a,b)=>a[0]-b[0]).map(markAudit))+'</details></section>'}
$('view').innerHTML=panelRevision()+(imprimiendoTodo?'':tablaMedidas(ajuste,clave)+selectorOpciones(ajuste))+html
}
window.addEventListener('beforeprint',()=>R.querySelectorAll('[data-id="view"] details').forEach(d=>d.open=true))
window.addEventListener('beforeunload',e=>{if(dirty){e.preventDefault();e.returnValue=''}})

// ---------- Suajes de las listas Digital México, Digital MTY y Suajes Láser Digital ----------
// Se leen de las listas que ya carga el sistema (window.eticomSuajesArmados, definida en index.html).
function suajesListas(){try{return window.eticomSuajesArmados?window.eticomSuajesArmados():[]}catch(e){return []}}
function numerosDe(t){return (String(t).match(/\d+(?:[.,]\d+)?/g)||[]).map(v=>Number(v.replace(',','.')))}
function suajeConDatos(s){const m=numerosDe(s.medida),c=Number(String(s.eje).replace(',','.'));return {...s,mEje:m[0]??null,mDes:m[1]??null,cav:Number.isInteger(c)&&c>0?c:null}}
function buscarSuaje(lista,numero){const s=suajesListas().find(x=>x.lista===lista&&x.numero===String(numero));return s?suajeConDatos(s):null}
function medidaCoincide(size,s){
  if(size===pendingField)return true
  const [a,b]=size.split(' × ').map(Number)
  return s.mEje!=null&&s.mDes!=null&&Math.abs(a-s.mEje)<=0.1&&Math.abs(b-s.mDes)<=0.1
}
function guardarSuaje(key,die){
  const o=leerPedido()
  o.dies=o.dies||{}
  if(die)o.dies[key]=die;else delete o.dies[key]
  guardarRegistroPedido(o)
}
function celdaSuaje(g,i){
  const d=(leerPedido().dies||{})[g.key],s=d?buscarSuaje(d.lista,d.numero):null
  let h='<input class="arm-suaje" data-g="'+i+'" aria-label="Número de suaje del grupo '+(i+1)+'" placeholder="Buscar suaje…" autocomplete="off" value="'+E(d?d.numero:'')+'">'
  if(d&&!s)h+='<small class="mal">El suaje '+E(d.numero)+' ya no aparece en la lista elegida.</small>'
  if(s){
    h+='<small>'+E(s.label)+' · '+E(s.medida)+' mm · '+E(s.forma)+(s.cav?'':' · sin cavidades capturadas')+'</small>'
    if(!medidaCoincide(g.size,s))h+='<small class="mal">⚠ La medida del suaje no coincide con la del grupo ('+E(g.size)+' mm).</small>'
    if(s.cav&&g.nReal&&g.nReal!==s.cav)h+='<small class="mal">Cavidades corregidas a mano (el suaje tiene '+s.cav+').</small>'
  }
  if(g.run==='JUEGO JUNTO'){
    if(!s)h+='<small class="mal">Frente y dorso juntos: elige un suaje cuyas observaciones digan frente y dorso.</small>'
    else if(!frenteDorso(s.obs))h+='<small class="mal">⚠ Las observaciones de este suaje no dicen frente y dorso'+(s.obs?' («'+E(s.obs)+'»)':'')+'. Confirma que sea el suaje correcto.</small>'
    else h+='<small class="si">✓ Suaje de frente y dorso: «'+E(s.obs)+'»</small>'
    if(g.nReal%2)h+='<small class="mal">Las cavidades deben ser pares (frente y dorso van de dos en dos).</small>'
  }
  return h
}
const frenteDorso=t=>/\b(FTE|FRENTE)\b/i.test(t||'')&&/\b(DSO|DORSO|REV|REVERSO)\b/i.test(t||'')
const SUG=$('sug')
function cerrarSug(){SUG.hidden=true;SUG.innerHTML=''}
function abrirSug(inp){
  const i=Number(inp.dataset.g),g=groups[i]
  if(!g)return
  const q=inp.value.trim().toUpperCase(),todos=suajesListas().map(suajeConDatos),conMedida=g.size!==pendingField
  let lista,titulo
  if(!todos.length){SUG.innerHTML='<div class="t">Las listas de suajes todavía no cargan. Espera unos segundos.</div>'}
  else{
    if(!q){
      lista=conMedida?todos.filter(s=>medidaCoincide(g.size,s)):[]
      titulo=conMedida?'Suajes con la medida '+g.size+' mm ('+lista.length+')':'Escribe el número de suaje'
    }else{
      lista=todos.filter(s=>{const n=s.numero.toUpperCase();return n===q||n.startsWith(q)||s.prod.toUpperCase()===q})
      lista.sort((a,b)=>(b.numero.toUpperCase()===q)-(a.numero.toUpperCase()===q)||(conMedida?(medidaCoincide(g.size,b)-medidaCoincide(g.size,a)):0)||a.numero.localeCompare(b.numero,'es',{numeric:true}))
      titulo=lista.length?'Suajes que empiezan con «'+E(q)+'» ('+lista.length+')':'No hay un suaje con ese número en Digital México, Digital MTY ni Láser Digital.'
    }
    SUG.innerHTML='<div class="t">'+titulo+'</div>'+lista.slice(0,40).map(s=>'<button type="button" class="arm-op" data-l="'+E(s.lista)+'" data-n="'+E(s.numero)+'" data-g="'+i+'">No. <b>'+E(s.numero)+'</b> · '+E(s.label)+' · '+E(s.medida)+' mm · '+E(s.forma)+' · <span class="si">'+(s.cav?s.cav+' al eje':'<span class="no">sin cavidades</span>')+'</span>'+(s.prod?' · # '+E(s.prod):'')+(s.obs?' · «'+E(s.obs)+'»':'')+(conMedida&&medidaCoincide(g.size,s)?' · ✓ misma medida':'')+(s.status?' · '+E(s.status):'')+'</button>').join('')+(lista.length>40?'<div class="t">Hay más. Escribe más dígitos para acotar.</div>':'')
  }
  SUG.hidden=false
  const r=inp.getBoundingClientRect(),h=SUG.offsetHeight,w=SUG.offsetWidth
  SUG.style.left=Math.max(8,Math.min(r.left,window.innerWidth-w-8))+'px'
  SUG.style.top=(r.bottom+h+8>window.innerHeight&&r.top>h+8?r.top-h-4:r.bottom+4)+'px'
}
function elegirSuaje(i,lista,numero){
  const g=groups[i],s=buscarSuaje(lista,numero)
  if(!g||!s)return
  guardarSuaje(g.key,{lista,numero:s.numero})
  if(s.cav)guardarCavidades(g.key,s.cav)
  dirty=true;cerrarSug();show(0)
}
R.addEventListener('input',e=>{if(e.target.classList?.contains('arm-suaje'))abrirSug(e.target)})
R.addEventListener('dragover',e=>{if(e.target.closest&&e.target.closest('.arm-carga'))e.preventDefault()})
R.addEventListener('drop',e=>{const z=e.target.closest&&e.target.closest('.arm-carga');if(!z)return;e.preventDefault();if(e.dataTransfer.files.length){$('file').files=e.dataTransfer.files;loadOrder()}})
R.addEventListener('focusin',e=>{if(e.target.classList?.contains('arm-suaje'))abrirSug(e.target)})
R.addEventListener('change',e=>{
  const t=e.target
  if(t.classList?.contains('arm-suaje')&&!t.value.trim()){const g=groups[Number(t.dataset.g)];if(g&&(leerPedido().dies||{})[g.key]){guardarSuaje(g.key,null);dirty=true;cerrarSug();show(0)}}
})
SUG.addEventListener('mousedown',e=>e.preventDefault())
SUG.addEventListener('click',e=>{const b=e.target.closest('.arm-op');if(b)elegirSuaje(Number(b.dataset.g),b.dataset.l,b.dataset.n)})
document.addEventListener('click',e=>{if(!SUG.hidden&&!e.target.closest('.arm-sug,.arm-suaje'))cerrarSug()})
document.addEventListener('keydown',e=>{if(e.key==='Escape')cerrarSug()})
window.addEventListener('scroll',e=>{if(!SUG.hidden&&!SUG.contains(e.target))cerrarSug()},true)
window.addEventListener('beforeprint',()=>{if(R.offsetParent){document.body.classList.add('arm-imprimiendo');if(page===2){imprimiendoTodo=true;show(2)}}})
// Arrastrar y soltar con el mouse o el dedo (no usa el arrastre nativo del navegador, que falla en varios equipos).
let arr=null
function limpiarArrastre(){
  if(!arr)return
  if(arr.ghost)arr.ghost.remove()
  if(arr.t)clearTimeout(arr.t)
  arr.c.classList.remove('arm-arrastrando')
  R.querySelectorAll('.arm-destino').forEach(x=>x.classList.remove('arm-destino'))
  arr=null
}
function bajoElPuntero(e){arr.ghost.style.display='none';const el=document.elementFromPoint(e.clientX,e.clientY);arr.ghost.style.display='';return el}
R.addEventListener('pointerdown',e=>{
  if(e.button!==0||e.target.closest('select'))return
  const c=e.target.closest('.arm-cel[data-id]');if(!c)return
  arr={c,gi:Number(c.dataset.gi),id:Number(c.dataset.id),x:e.clientX,y:e.clientY,ghost:null}
})
window.addEventListener('pointermove',e=>{
  if(!arr)return
  if(!arr.ghost){
    if(Math.hypot(e.clientX-arr.x,e.clientY-arr.y)<6)return
    const g=arr.c.cloneNode(true);g.classList.add('arm-fantasma');g.style.width=arr.c.offsetWidth+'px';R.appendChild(g);arr.ghost=g;arr.c.classList.add('arm-arrastrando')
  }
  arr.ghost.style.left=(e.clientX+8)+'px';arr.ghost.style.top=(e.clientY+8)+'px'
  e.preventDefault()
  R.querySelectorAll('.arm-destino').forEach(x=>x.classList.remove('arm-destino'))
  const el=bajoElPuntero(e),dest=el&&(el.closest('.arm-cel[data-id]')||el.closest('.arm-rail')||el.closest('.arm-hojas button'))
  if(dest&&!(dest.dataset.id&&Number(dest.dataset.id)===arr.id))dest.classList.add('arm-destino')
  // Si te detienes sobre una flecha ◄ ► mientras arrastras, cambia de hoja para llegar a armados que no se ven.
  const flecha=el&&el.closest('.arm-hojas button')
  if(flecha&&!flecha.disabled){if(!arr.t){const d=flecha.getAttribute('aria-label').includes('siguiente')?1:-1;arr.t=setTimeout(()=>{arr.t=null;if(arr)ARM.hoja(arr.gi,d)},550)}}
  else if(arr.t){clearTimeout(arr.t);arr.t=null}
})
window.addEventListener('pointerup',e=>{
  if(!arr)return
  if(!arr.ghost){arr=null;return}
  const el=bajoElPuntero(e),a=arr
  limpiarArrastre()
  const celda=el&&el.closest('.arm-cel[data-id]'),riel=el&&el.closest('.arm-rail[data-gi]')
  if(celda&&Number(celda.dataset.id)!==a.id)ARM.intercambiar(a.gi,a.id,Number(celda.dataset.gi),Number(celda.dataset.id),null)
  else if(!celda&&riel)ARM.intercambiar(a.gi,a.id,Number(riel.dataset.gi),null,Number(riel.dataset.slot))
})
window.addEventListener('pointercancel',limpiarArrastre)
window.addEventListener('afterprint',()=>{document.body.classList.remove('arm-imprimiendo');if(imprimiendoTodo){imprimiendoTodo=false;show(2)}})
window.ARM={cargarEjemplo,datos:leerDatosExportacion,modo:m=>{modoFirma=JSON.stringify(datosPedido);modo=m;modoAuto=false;manual.clear();show(2)},
  hoja:(gi,d)=>{const k=groups[gi].key;hojas.set(k,Math.max(0,(hojas.get(k)||0)+d));show(2)},
  auto:gi=>{manual.delete(groups[gi].key);show(2)},
  arrastrar:(e,gi,id)=>{e.dataTransfer.setData('text/plain',gi+':'+id)},
  soltarSobre:(e,gi,idB)=>{e.preventDefault();e.stopPropagation();const [a,id]=(e.dataTransfer.getData('text/plain')||'').split(':');if(id)ARM.intercambiar(Number(a),Number(id),gi,idB,null)},
  soltar:(e,gi,lugar)=>{e.preventDefault();const [a,id]=(e.dataTransfer.getData('text/plain')||'').split(':');if(id)ARM.intercambiar(Number(a),Number(id),gi,null,Number(lugar))},
  cambiar:(gi,idA,valB)=>{if(valB)ARM.intercambiar(gi,idA,gi,Number(valB),null)},
  // Siempre uno por otro: dos SKU se cambian de armado entre sí. Solo dentro de la misma medida, acabado, suaje y material.
  intercambiar:(gi0,idA,gi,idB,lugar)=>{
    const g=groups[gi],g0=groups[gi0]
    if(!g0||!g)return
    if(g0.key!==g.key){avisoManual.set(g.key,'No se puede: ese SKU es de otra medida, acabado, suaje o material ('+g0.size+' mm · '+g0.finish+'). Solo se intercambian etiquetas idénticas.');show(2);return}
    // Solo se intercambian etiquetas idénticas (mismas piezas pedidas, mismas cavidades y mismas piezas por cavidad): la producción no cambia.
    const base=manual.get(g.key)||(ultimoPlan.get(g.key)||[]).filter(p=>p.t).map(p=>({t:p.t,parts:p.parts.map(([x,k])=>[x.id,k])}))
    const item=id=>g.items.find(x=>x.id===id),donde=id=>base.findIndex(s=>s.parts.some(([i])=>i===id))
    const celda=id=>{const s=base[donde(id)];return {s,k:s.parts.find(([i])=>i===id)[1],q:item(id).q}}
    if(donde(idA)<0||(idB!=null&&donde(idB)<0))return
    const a=celda(idA)
    const igual=b=>b!==idA&&donde(b)!==donde(idA)&&base[donde(b)].t===a.s.t&&celda(b).k===a.k&&celda(b).q===a.q
    let par=null,intento=false
    if(idB!=null){intento=donde(idB)!==donde(idA);if(igual(idB))par=idB}
    else if(lugar&&base[lugar-1]&&lugar-1!==donde(idA)){intento=true;const c=base[lugar-1].parts.map(([i])=>i).find(igual);if(c!==undefined)par=c}
    if(par==null){if(intento)avisoManual.set(g.key,'No se puede: solo se intercambian etiquetas idénticas (mismas piezas pedidas, mismas cavidades y mismas piezas por cavidad), para no producir más ni menos.');show(2);return}
    manual.set(g.key,base.map(s=>({t:s.t,parts:s.parts.map(([i,k])=>[i===idA?par:i===par?idA:i,k])})))
    dirty=true;show(2)},
  show,detail,edit,removeSku,reviewGroup,setCap,save,loadOrder,
  print:()=>window.print(),cerrar:id=>$(id).close(),todo:()=>{reviewKey=null;show(2)},nuevo,elegirArchivo:()=>$('file').click()}

show(0)
}
})();
