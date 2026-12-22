#include <math.h>
void depth(int nt,const int*T,const float*P,int W,int H,float*Z,int*I){
 for(int t=0;t<nt;t++){const int*q=T+3*t;const float*a=P+3*q[0],*b=P+3*q[1],*c=P+3*q[2];
  float ar=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]); if(fabsf(ar)<1e-9)continue;
  int x0=floorf(fminf(a[0],fminf(b[0],c[0]))),x1=ceilf(fmaxf(a[0],fmaxf(b[0],c[0]))),y0=floorf(fminf(a[1],fminf(b[1],c[1]))),y1=ceilf(fmaxf(a[1],fmaxf(b[1],c[1])));
  if(x0<0)x0=0;if(y0<0)y0=0;if(x1>=W)x1=W-1;if(y1>=H)y1=H-1;
  for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){float px=x+.5f,py=y+.5f;
   float w1=((px-a[0])*(c[1]-a[1])-(py-a[1])*(c[0]-a[0]))/ar,w2=((b[0]-a[0])*(py-a[1])-(b[1]-a[1])*(px-a[0]))/ar,w0=1-w1-w2;
   if(w0<0||w1<0||w2<0)continue; float z=w0*a[2]+w1*b[2]+w2*c[2]; if(z<Z[y*W+x]){Z[y*W+x]=z;I[y*W+x]=t;}
  }}}
