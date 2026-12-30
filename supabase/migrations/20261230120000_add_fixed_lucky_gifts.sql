-- Add five fixed-price "presentes da sorte". No random draw, multiplier or wager.
insert into public.gift_catalog(name,coin_price,diamond_reward,animation_key,is_active)
select seed.name,seed.coin_price,seed.diamond_reward,seed.animation_key,true
from (values
  ('Sino da Sorte',20,2,'luck_bell'),
  ('Estrela da Sorte',50,5,'luck_star'),
  ('Trevo da Sorte',100,10,'luck_clover'),
  ('Caixa da Sorte',250,25,'luck_box'),
  ('Coroa da Sorte',500,50,'luck_crown')
) as seed(name,coin_price,diamond_reward,animation_key)
where not exists(select 1 from public.gift_catalog g where g.name=seed.name);
