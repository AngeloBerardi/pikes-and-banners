// Where the parts of a figure cross one another, and whether it shows.
// crossings(): every segment along which two triangles of different parts meet; lit(): the ones in sight.
#include <math.h>
#include <stdlib.h>
#include <string.h>
typedef float F;
static inline void sub(const F*a,const F*b,F*o){o[0]=a[0]-b[0];o[1]=a[1]-b[1];o[2]=a[2]-b[2];}
static inline F dot(const F*a,const F*b){return a[0]*b[0]+a[1]*b[1]+a[2]*b[2];}
static inline void cross(const F*a,const F*b,F*o){o[0]=a[1]*b[2]-a[2]*b[1];o[1]=a[2]*b[0]-a[0]*b[2];o[2]=a[0]*b[1]-a[1]*b[0];}
// the piece of triangle t that lies on plane (n,d): two points; 0 if none
static int cutp(const F*a,const F*b,const F*c,const F*n,F d,F o[2][3]){
  const F*p[3]={a,b,c}; F s[3]; for(int i=0;i<3;i++){s[i]=dot(p[i],n)-d; if(fabsf(s[i])<1e-7f)s[i]=1e-7f;} int k=0;
  for(int i=0;i<3;i++){int j=(i+1)%3; if((s[i]>0)!=(s[j]>0)&&k<2){F t=s[i]/(s[i]-s[j]); for(int q=0;q<3;q++)o[k][q]=p[i][q]+(p[j][q]-p[i][q])*t; k++;}}
  return k==2;}
static int meet(const F*a0,const F*a1,const F*a2,const F*b0,const F*b1,const F*b2,F*o){
  F e1[3],e2[3],n1[3],n2[3]; sub(a1,a0,e1);sub(a2,a0,e2);cross(e1,e2,n1); sub(b1,b0,e1);sub(b2,b0,e2);cross(e1,e2,n2);
  F A[2][3],B[2][3]; if(!cutp(a0,a1,a2,n2,dot(b0,n2),A))return 0; if(!cutp(b0,b1,b2,n1,dot(a0,n1),B))return 0;
  F D[3]; cross(n1,n2,D); F l=sqrtf(dot(D,D)); if(l<1e-14f)return 0; for(int i=0;i<3;i++)D[i]/=l;
  F x0=dot(A[0],D),x1=dot(A[1],D),y0=dot(B[0],D),y1=dot(B[1],D); F*pa=A[0],*pb=A[1],*qa=B[0],*qb=B[1]; if(x0>x1){F t=x0;x0=x1;x1=t;F*q=pa;pa=pb;pb=q;} if(y0>y1){F t=y0;y0=y1;y1=t;F*q=qa;qa=qb;qb=q;}
  F lo=x0>y0?x0:y0,hi=x1<y1?x1:y1; if(hi-lo<1e-5f)return 0; F*l0=x0>y0?pa:qa,*h0=x1<y1?pb:qb; memcpy(o,l0,12);memcpy(o+3,h0,12);return 1;}
// P: points, T: triangles, G: part of each triangle, ok[ng*ng]: pairs to look at. out: 6 floats a segment, pair: two triangles
int crossings(const F*P,const int*T,const int*G,int nt,int ng,const unsigned char*ok,F*out,int*pair,int max){
  const F h=.05f; F lo[3]={1e9,1e9,1e9},hi[3]={-1e9,-1e9,-1e9}; for(int i=0;i<nt*3;i++)for(int k=0;k<3;k++){F v=P[T[i]*3+k]; if(v<lo[k])lo[k]=v; if(v>hi[k])hi[k]=v;}
  int n[3]; for(int k=0;k<3;k++)n[k]=(int)((hi[k]-lo[k])/h)+1; int N=n[0]*n[1]*n[2]; int*st=calloc(N+1,4); F*bx=malloc(nt*24);
  #define CELL(v,k) ((int)(((v)-lo[k])/h))
  for(int t=0;t<nt;t++){F*b=bx+t*6; for(int k=0;k<3;k++){F a=P[T[t*3]*3+k],c=P[T[t*3+1]*3+k],d=P[T[t*3+2]*3+k]; b[k]=fminf(a,fminf(c,d)); b[k+3]=fmaxf(a,fmaxf(c,d));}
    for(int x=CELL(b[0],0);x<=CELL(b[3],0);x++)for(int y=CELL(b[1],1);y<=CELL(b[4],1);y++)for(int z=CELL(b[2],2);z<=CELL(b[5],2);z++)st[(x*n[1]+y)*n[2]+z+1]++;}
  for(int i=0;i<N;i++)st[i+1]+=st[i]; int*it=malloc(4*(st[N]+1)); int*at=malloc(4*(N+1)); memcpy(at,st,4*(N+1));
  for(int t=0;t<nt;t++){F*b=bx+t*6; for(int x=CELL(b[0],0);x<=CELL(b[3],0);x++)for(int y=CELL(b[1],1);y<=CELL(b[4],1);y++)for(int z=CELL(b[2],2);z<=CELL(b[5],2);z++)it[at[(x*n[1]+y)*n[2]+z]++]=t;}
  int c=0; for(int i=0;i<N;i++)for(int a=st[i];a<st[i+1];a++)for(int b=a+1;b<st[i+1];b++){int s=it[a],t=it[b]; if(!ok[G[s]*ng+G[t]])continue; F*u=bx+s*6,*v=bx+t*6; int skip=0; F m[3]; for(int k=0;k<3;k++){if(u[k]>v[k+3]||v[k]>u[k+3]){skip=1;break;} m[k]=fmaxf(u[k],v[k]);} if(skip)continue;
    if((CELL(m[0],0)*n[1]+CELL(m[1],1))*n[2]+CELL(m[2],2)!=i)continue;     // each pair once
    if(c<max&&meet(P+T[s*3]*3,P+T[s*3+1]*3,P+T[s*3+2]*3,P+T[t*3]*3,P+T[t*3+1]*3,P+T[t*3+2]*3,out+c*6)){pair[c*2]=s;pair[c*2+1]=t;c++;}}
  free(st);free(it);free(at);free(bx);return c;}
// depth and triangle seen from one side. S: screen x, y, depth (small = near) per point. The game draws both
// faces: a triangle seen from behind is written as t + nt
void draw(const F*S,const int*T,const int*G,int nt,int w,int h,F*Z,int*I){
  for(int i=0;i<w*h;i++){Z[i]=1e9f;I[i]=-1;}
  for(int t=0;t<nt;t++){const F*a=S+T[t*3]*3,*b=S+T[t*3+1]*3,*c=S+T[t*3+2]*3; F ar=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]); if(fabsf(ar)<=1e-9f)continue; F iv=1/ar; int id=ar>0?t:t+nt;
    int x0=(int)fmaxf(0,ceilf(fminf(a[0],fminf(b[0],c[0]))-.5f)),x1=(int)fminf(w-1,floorf(fmaxf(a[0],fmaxf(b[0],c[0]))-.5f)),y0=(int)fmaxf(0,ceilf(fminf(a[1],fminf(b[1],c[1]))-.5f)),y1=(int)fminf(h-1,floorf(fmaxf(a[1],fmaxf(b[1],c[1]))-.5f));
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){F px=x+.5f,py=y+.5f; F u=((b[0]-px)*(c[1]-py)-(b[1]-py)*(c[0]-px))*iv,v=((c[0]-px)*(a[1]-py)-(c[1]-py)*(a[0]-px))*iv,k=1-u-v; if(u<0||v<0||k<0)continue; F z=u*a[2]+v*b[2]+k*c[2]; if(z<Z[y*w+x]){Z[y*w+x]=z;I[y*w+x]=id;}}}}
