#include <stdio.h>
#include <vector>
// Host test of the M frame: used by build/selftest_mframe.sh. Writes the picture as PPM.
#include "cluster/video/hardware_pixels.hpp"
typedef nbt::cluster::VideoProfile P;
int main(int c,char**v){ const unsigned st=2304; std::vector<uint8_t> s(st*313),d(620*313*4+16,0xCC);
 for(unsigned y=0;y<313;y++)for(unsigned x=0;x<522;x++){uint8_t*p=&s[y*st+x*4];p[0]=60+x/12;p[1]=50+y/8;p[2]=45;p[3]=7;}
 if(!aa_cluster::pack_scaled_hardware_picture(&s[0],522,313,st,&d[0]))return 1;
 unsigned bad=0,ink=0,al=0,over=0;
 for(unsigned y=0;y<313;y++)for(unsigned x=0;x<620;x++){uint8_t*p=&d[(y*620+x)*4]; if(p[3]!=255)al++;
  if(x>=49&&x<571){if(memcmp(p,&s[y*st+(x-49)*4],3))bad++;} else if(p[0]|p[1]|p[2])ink++;}
 for(int i=0;i<16;i++)if(d[620*313*4+i]!=0xCC)over++;
 printf("map pixels changed %u, side pixels drawn %u, wrong alpha %u, written past end %u\n",bad,ink,al,over);
 FILE*f=fopen(v[1],"wb");fprintf(f,"P6 620 313 255\n");for(unsigned i=0;i<620*313;i++){fputc(d[i*4+2],f);fputc(d[i*4+1],f);fputc(d[i*4],f);}fclose(f);return bad||al||over;}
