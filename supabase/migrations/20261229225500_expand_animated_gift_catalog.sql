insert into public.gift_catalog(name,coin_price,diamond_reward,animation_key,is_active)
select v.name,v.coin_price,v.diamond_reward,v.animation_key,true
from (values
 ('Castelo Real',1200,180,'castle_3d_loop'),
 ('Casamento',2500,375,'wedding_3d_loop'),
 ('Carro Esportivo',800,120,'sports_car_3d_loop'),
 ('Jato Particular',5000,750,'private_jet_3d_loop')
) as v(name,coin_price,diamond_reward,animation_key)
where not exists(select 1 from public.gift_catalog g where lower(g.name)=lower(v.name));