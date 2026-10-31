import { useEffect, useState } from 'react'
import { BadgeCheck, Check, ClipboardList, X } from 'lucide-react'
import { supabase } from '../../lib/supabase'

type QueueRow = { id:string; title?:string; name?:string; reason?:string; details?:string; created_at?:string; target_type?:string }
type CategoryRow = { id:string; kind:'market'|'deal'; slug:string; label_fr:string; label_ar:string; sort_order:number; is_active:boolean }
export default function AdminDashboard({close,onMessage}:{close:()=>void;onMessage:(m:string)=>void}) {
  const [allowed,setAllowed]=useState<boolean|null>(null)
  const [loading,setLoading]=useState(true)
  const [queues,setQueues]=useState<Record<string,QueueRow[]>>({listings:[],businesses:[],offers:[],reports:[]})
  const [categories,setCategories]=useState<CategoryRow[]>([])
  const [counts,setCounts]=useState({activeListings:0,pendingReviews:0,activeOffers:0,openReports:0})
  async function refresh(){
    if(!supabase){setAllowed(false);setLoading(false);return}
    const gate=await supabase.rpc('is_current_user_admin')
    if(gate.error||gate.data!==true){setAllowed(false);setLoading(false);return}
    setAllowed(true)
    const [listings,businesses,offers,reports,activeListings,activeOffers,categoryRows]=await Promise.all([
      supabase.from('listings').select('id,title,created_at').eq('status','pending').order('created_at'),
      supabase.from('businesses').select('id,name,created_at').eq('status','pending').order('created_at'),
      supabase.from('offers').select('id,title,created_at').eq('status','pending').order('created_at'),
      supabase.from('reports').select('id,reason,details,target_type,created_at').in('status',['open','reviewing']).order('created_at'),
      supabase.from('listings').select('id',{count:'exact',head:true}).eq('status','active'),
      supabase.from('offers').select('id',{count:'exact',head:true}).eq('status','active').eq('verified',true).gt('expires_at',new Date().toISOString()),
      supabase.from('categories').select('id,kind,slug,label_fr,label_ar,sort_order,is_active').order('kind').order('sort_order')
    ])
    setQueues({listings:listings.data??[],businesses:businesses.data??[],offers:offers.data??[],reports:reports.data??[]});setCategories(categoryRows.data??[]);setCounts({activeListings:activeListings.count??0,pendingReviews:(listings.data?.length??0)+(businesses.data?.length??0)+(offers.data?.length??0),activeOffers:activeOffers.count??0,openReports:reports.data?.length??0});setLoading(false)
  }
  useEffect(()=>{void refresh()},[])
  async function review(table:'listings'|'businesses'|'offers',row:QueueRow,approve:boolean){
    if(!supabase)return
    const user=(await supabase.auth.getUser()).data.user;if(!user)return
    const values=table==='listings'?{status:approve?'active':'rejected',moderated_by:user.id,moderated_at:new Date().toISOString()}:table==='businesses'?{status:approve?'verified':'rejected',verified_by:user.id,verified_at:approve?new Date().toISOString():null}:{status:approve?'active':'rejected',verified:approve,moderated_by:user.id,moderated_at:new Date().toISOString()}
    const result=await supabase.from(table).update(values).eq('id',row.id)
    if(result.error){onMessage(result.error.message);return}
    const kind=table==='listings'?'listing':table==='businesses'?'business':'offer'
    const audit=await supabase.from('audit_events').insert({actor_id:user.id,action:`${kind}_${approve?(table==='businesses'?'verified':'approved'):'rejected'}`,entity_type:kind,entity_id:row.id})
    if(audit.error){onMessage('Action enregistrée, mais journal d’audit incomplet: '+audit.error.message);await refresh();return}
    onMessage(approve?'Élément approuvé.':'Élément refusé.');await refresh()
  }
  async function reviewReport(row:QueueRow,resolve:boolean){
    if(!supabase)return;const user=(await supabase.auth.getUser()).data.user;if(!user)return
    const result=await supabase.from('reports').update({status:resolve?'resolved':'dismissed',reviewed_by:user.id,reviewed_at:new Date().toISOString(),action_taken:resolve?'Examined by admin':'Dismissed by admin'}).eq('id',row.id)
    if(result.error){onMessage(result.error.message);return}const audit=await supabase.from('audit_events').insert({actor_id:user.id,action:resolve?'report_resolved':'report_dismissed',entity_type:'report',entity_id:row.id});if(audit.error){onMessage('Signalement traité, mais journal d’audit incomplet: '+audit.error.message);await refresh();return}onMessage('Signalement traité.');await refresh()
  }
  async function addCategory(e:React.FormEvent<HTMLFormElement>){e.preventDefault();if(!supabase)return;const user=(await supabase.auth.getUser()).data.user;if(!user)return;const f=new FormData(e.currentTarget);const result=await supabase.from('categories').insert({kind:String(f.get('kind')),slug:String(f.get('slug')).toLowerCase().replace(/[^a-z0-9-]/g,'-'),label_fr:String(f.get('label_fr')),label_ar:String(f.get('label_ar')),sort_order:categories.length+1,is_active:true}).select('id').single();if(result.error){onMessage(result.error.message);return}const audit=await supabase.from('audit_events').insert({actor_id:user.id,action:'category_changed',entity_type:'category',entity_id:result.data.id});if(audit.error){onMessage(audit.error.message);return}onMessage('Catégorie ajoutée.');await refresh()}
  async function toggleCategory(row:CategoryRow){if(!supabase)return;const user=(await supabase.auth.getUser()).data.user;if(!user)return;const result=await supabase.from('categories').update({is_active:!row.is_active}).eq('id',row.id);if(result.error){onMessage(result.error.message);return}await supabase.from('audit_events').insert({actor_id:user.id,action:'category_changed',entity_type:'category',entity_id:row.id,note:row.is_active?'Désactivée':'Réactivée'});await refresh()}
  const total=Object.values(queues).reduce((s,q)=>s+q.length,0)
  if(loading)return <div className="admin-state">Vérification des droits…</div>
  if(!allowed)return <div className="admin-state"><span>⛨</span><h2>Accès administrateur requis</h2><p>Votre rôle est vérifié par la base de données. Un propriétaire du projet doit attribuer le rôle admin via SQL.</p><button onClick={close}>Fermer</button></div>
  return <div className="admin-panel"><header><div><span className="admin-kicker"><BadgeCheck size={15}/> WASLA · MODÉRATION</span><h2>File de modération</h2><p>{total} élément{total===1?'':'s'} en attente</p></div><button onClick={close} aria-label="Fermer"><X/></button></header>
    <div className="admin-counts"><div><b>{counts.activeListings}</b><span>Annonces actives</span></div><div><b>{counts.pendingReviews}</b><span>À vérifier</span></div><div><b>{counts.activeOffers}</b><span>Offres actives</span></div><div><b>{counts.openReports}</b><span>Signalements</span></div></div>
    {(['listings','businesses','offers','reports'] as const).map(key=><section className="admin-queue" key={key}><h3><ClipboardList size={16}/>{key==='listings'?'Annonces':key==='businesses'?'Commerces':key==='offers'?'Offres':'Signalements'} <small>{queues[key].length}</small></h3>{queues[key].length?queues[key].map(row=><article key={row.id}><div><b>{row.title??row.name??row.reason}</b><p>{row.details??(row.created_at?new Date(row.created_at).toLocaleString():'')}</p></div><div className="admin-actions">{key==='reports'?<><button className="admin-approve" onClick={()=>void reviewReport(row,true)}><Check size={14}/>Traité</button><button className="admin-reject" onClick={()=>void reviewReport(row,false)}><X size={14}/>Écarter</button></>:<><button className="admin-approve" onClick={()=>void review(key,row,true)}><Check size={14}/>Approuver</button><button className="admin-reject" onClick={()=>void review(key,row,false)}><X size={14}/>Refuser</button></>}</div></article>):<p className="admin-empty">Aucun élément en attente.</p>}</section>)}
    <section className="admin-queue"><h3><ClipboardList size={16}/>Catégories <small>{categories.length}</small></h3><div className="category-admin-list">{categories.map(row=><article key={row.id}><div><b>{row.label_fr} · {row.label_ar}</b><p>{row.kind} / {row.slug}</p></div><button className={row.is_active?'admin-reject':'admin-approve'} onClick={()=>void toggleCategory(row)}>{row.is_active?'Désactiver':'Activer'}</button></article>)}</div><form className="category-admin-form" onSubmit={addCategory}><select name="kind" aria-label="Type de catégorie"><option value="market">Market</option><option value="deal">Deals</option></select><input name="slug" required placeholder="slug"/><input name="label_fr" required placeholder="Libellé français"/><input name="label_ar" required placeholder="الاسم بالعربية"/><button className="admin-approve">Ajouter</button></form></section>
  </div>
}
