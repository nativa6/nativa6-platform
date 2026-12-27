-- Initial non-monetary catalog items for UI/testing. Prices are virtual coin values only.
insert into public.gift_catalog(name,coin_price,diamond_reward,animation_key,is_active)
select seed.name,seed.coin_price,seed.diamond_reward,seed.animation_key,true
from (values
 ('Rosa',10,1,'rose_pop'),
 ('Coração',25,3,'heart_burst'),
 ('Coroa',100,15,'crown_glow'),
 ('Estrela',50,7,'star_shine')
) as seed(name,coin_price,diamond_reward,animation_key)
where not exists(select 1 from public.gift_catalog g where g.name=seed.name);
