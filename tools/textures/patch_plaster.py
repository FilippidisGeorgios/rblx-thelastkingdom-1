import bpy, numpy as np, os
D='assets/Materials/grey_plaster_03/'
def load(p):
    im=bpy.data.images.load(os.path.abspath(p)); im.colorspace_settings.name='Non-Color'
    w,h=im.size; px=np.empty(w*h*4,np.float32); im.pixels.foreach_get(px); return px.reshape(h,w,4)[::-1,:,:3].copy()
def save(a,p):
    h,w=a.shape[:2]; o=np.ones((h,w,4),np.float32); o[...,:3]=a[::-1]
    r=bpy.data.images.new('o',w,h,alpha=False); r.colorspace_settings.name='Non-Color'; r.pixels.foreach_set(o.ravel()); r.filepath_raw=os.path.abspath(p); r.file_format='JPEG'; r.save()
# what to cover: x, y, radius ; where the clean plaster comes from: dx, dy
S=[(150,238,58,150,90),(840,242,56,-150,60),(341,982,46,150,-70),(896,40,26,-90,30),(62,168,34,60,150),(183,140,14,60,160),(943,743,22,-80,40),(868,322,20,-70,60),(975,414,20,-80,40),(695,696,26,-80,60),(20,415,34,120,60),(62,127,60,180,190)]
for f in ('Color_tlk.jpg','nor_gl_1k.jpg','Rough_1k.jpg'):
    a=load(D+f); n=a.shape[0]; k=n/1024
    yy,xx=np.mgrid[0:n,0:n]
    for x,y,r,dx,dy in S:
        x,y,r,dx,dy=x*k,y*k,r*k,int(dx*k),int(dy*k)
        ddx=np.minimum(abs(xx-x),n-abs(xx-x)); ddy=np.minimum(abs(yy-y),n-abs(yy-y))
        d=np.hypot(ddx,ddy)/r
        m=np.clip((1-d)/0.45,0,1); m=(m*m*(3-2*m))[...,None]
        src=np.roll(np.roll(a,-dy,0),-dx,1)
        if f.startswith('Color'):  # keep the light and dark of the place: match the mean on the rim
            rim=(d>0.8)&(d<1.15); src=src+(a[rim].mean(0)-src[rim].mean(0))
        a=a*(1-m)+src*m
    save(np.clip(a,0,1),D+f.replace('.jpg','_clean.jpg').replace('_1k_clean','_clean').replace('_tlk_clean','_clean'))
