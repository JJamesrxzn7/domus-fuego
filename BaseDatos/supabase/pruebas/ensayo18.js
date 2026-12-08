// Ensayo del parche 18 (fecha de entrega como date). Uso, desde la carpeta API:
//   node ../BaseDatos/supabase/pruebas/ensayo18.js            → ensaya y deshace todo
//   node ../BaseDatos/supabase/pruebas/ensayo18.js aplicar    → aplica el parche (pedir OK antes)
// Guarda y restaura los contadores (seq_*) al ensayar.
const fs=require('fs');const D=require(process.cwd()+'/src/models/database.js');const db=D.obtener();
class Deshacer extends Error {}
const partes=fs.readFileSync('../BaseDatos/supabase/18_fecha_entrega.sql','utf8').replace(/^\/\*[\s\S]*?\*\//,'')
  .split(/\n(?=(?:create |drop view|alter table|drop trigger|do \$\$|-- ))/).map(p=>p.replace(/^(--.*\n)+/,'').trim()).filter(Boolean).map(p=>p.replace(/;\s*$/,''));
const modo=process.argv[2]||'ensayo';
(async()=>{
 const seqs=await db.prisma.$queryRaw`select sequencename::text s, last_value::bigint v from pg_sequences where schemaname='public'`;
 const r=[];
 try{ await db.prisma.$transaction(async(tx)=>{
  const q=(s)=>tx.$queryRawUnsafe(s);
  for(const p of partes) await tx.$executeRawUnsafe(p);
  r.push('partes aplicadas: '+partes.length);
  if(modo==='aplicar') return;
  const paso=async(k,s)=>{await tx.$executeRawUnsafe('savepoint p');try{await tx.$executeRawUnsafe(s);await tx.$executeRawUnsafe('release savepoint p');r.push(k+': OK');}catch(e){await tx.$executeRawUnsafe('rollback to savepoint p');r.push(k+': ✗ '+((e.meta?.message||e.message).match(/Message: `([\s\S]*)`/)?.[1]||e.message.split('\n').pop()));}};
  const uno=async(s)=>(await q(s))[0]||{};
  r.push('órdenes tras convertir: '+(await q(`select id_compra::text id, to_char(oc_fecha at time zone 'America/Guayaquil','YYYY-MM-DD HH24:MI') creada, oc_fechaentrega::text entrega from compras order by 1`)).map(x=>`${x.id} creada ${x.creada} → entrega ${x.entrega}`).join('; '));
  const prov=`(select id_proveedor from proveedores where estado_prv='ACT' limit 1)`;
  await paso('crear con entrega en el pasado (debe fallar)',`select sp_compra_crear(${prov},'2026-12-01'::timestamptz)`);
  await paso('crear con entrega hoy',`select sp_compra_crear(${prov},fn_hoy()::timestamptz)`);
  await paso('crear con entrega mañana',`select sp_compra_crear(${prov},(fn_hoy()+1)::timestamptz)`);
  r.push('última creada: '+JSON.stringify(await uno(`select id_compra::text id, oc_fechaentrega::text entrega from compras order by id_compra desc limit 1`)));
  await paso('update a entrega anterior a la orden (debe fallar)',`update compras set oc_fechaentrega='2026-01-01' where id_compra=(select min(id_compra) from compras)`);
  await paso('vistas siguen funcionando',`select count(*) from vw_compras_proveedores, vw_compras_recepciones`);
  throw new Deshacer();
 },{timeout:60000}); }catch(e){ if(!(e instanceof Deshacer)) r.push('ERROR '+e.message); }
 if(modo!=='aplicar') for(const s of seqs) await db.prisma.$executeRawUnsafe(s.v===null?`select setval('${s.s}', 1, false)`:`select setval('${s.s}', ${s.v})`);
 const [t]=await db.prisma.$queryRaw`select count(*)::int n from pg_trigger where tgname in (select tgname from pg_trigger where tgname = 'trg_recepciones_estado')`;
 console.log(r.join('\n')); console.log('columna ya es date en la base:', t.n);
})().finally(()=>db.prisma.$disconnect());
